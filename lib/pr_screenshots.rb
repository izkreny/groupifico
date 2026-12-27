require "fileutils"
require "json"
require "net/http"
require "open3"
require "socket"
require "yaml"

# Plain Ruby, no Rails: `bin/pr-screenshots` runs outside the app and starts two copies of it as servers, so loading the app here would be a third.
module PrScreenshots
  TOOL_VAR = "CAPTURE_PATH".freeze
  SIZES = { "desktop" => [ 1280, 800 ], "phone" => [ 390, 844 ] }.freeze
  PICKER = "[data-picker]".freeze
  VIA = "via `bin/pr-screenshots`, screenshots per criterion".freeze
  DISCLAIMER = "> 🤖 Written by AI --- read/modified by izkreny! 🤓".freeze
  HEADER = "#{DISCLAIMER}\n>\n> #{VIA}".freeze
  UPLOAD = "](https://github.com/user-attachments/assets/".freeze
  MINT = 'puts Rails.application.routes.url_helpers.sign_in_url(token: SignInToken.mint(User.find_by!(email: ARGV[0])), host: "127.0.0.1", port: ARGV[1])'.freeze

  class Error < StandardError; end

  def self.tool!
    path = ENV[TOOL_VAR].to_s.strip
    raise Error, "#{TOOL_VAR} is not set: point it at the screenshot tool." if path.empty?
    raise Error, "#{TOOL_VAR} is set to #{path.inspect}, which is not a file." unless File.file?(path)

    path
  end

  # WHY: a comment that only quotes the via line, or another author's, is not one this script posted, and deleting it would destroy somebody's words.
  def self.earlier(comments, login:, posted:)
    comments.filter_map { it["id"].to_s if it["login"] == login && it["body"].gsub("\r\n", "\n").start_with?(HEADER) } - [ posted.to_s ]
  end

  def self.uploaded?(body, count) = !body.include?("](./") && body.scan(UPLOAD).size == count

  Side = Data.define(:name, :dir, :port) do
    def base = "http://127.0.0.1:#{port}"
  end

  Shot = Data.define(:name, :heading, :url, :route, :as, :steps, :wait, :alt, :before) do
    def sides(all) = before ? all.reject { it.name == "before" } : all

    def plan(all, chromium:)
      shown = sides(all)

      {
        chromium:, colorScheme: "light", sizes: SIZES, remove: [ PICKER ],
        contexts: shown.to_h { [ it.name, { base: it.base, steps: sign_in(it) } ] },
        shots: [ { name:, contexts: shown.map(&:name), url:, steps:, wait: }.compact ]
      }
    end

    def files = SIZES.keys.to_h { |size| [ size, %w[ before after ].to_h { [ it, "#{name}-#{it}-#{size}.png" ] } ] }

    def pngs = files.values.flat_map { it.values_at(*(before ? %w[ after ] : %w[ before after ])) }

    def table
      rows = SIZES.keys.map do |size|
        "| #{size.capitalize} | #{before || cell("before", size)} | #{cell("after", size)} |"
      end

      [ "| | Before | After |", "| --- | --- | --- |", *rows ].join("\n")
    end

    private
      # WHY: a link is redeemed by the server whose `secret_key_base` minted it, and each export keeps its own, so each side mints in its own directory, and only when its context is first used, since redeeming spends every link the user holds.
      def sign_in(side)
        return [] unless as

        [
          { goto: { cmd: [ "bin/rails", "runner", MINT, as, side.port.to_s ], cwd: side.dir } },
          { click: "form[action='/sign_in'] button" },
          { waitPathNot: "/sign_in" }
        ]
      end

      def cell(side, size)
        label = [ "#{side.capitalize}, #{size}", alt&.fetch(side, nil) ].compact.join(": ")
        "![#{label}](./#{files.dig(size, side)})<br>`#{route}`"
      end
  end

  Section = Data.define(:heading, :text, :shot)

  Comment = Data.define(:intro, :sections) do
    def self.load(path)
      data = YAML.safe_load_file(path)
      sections = Array(data["sections"]).each_with_index.map do |section, index|
        heading = section.fetch("heading") { raise Error, "section #{index + 1} of #{path} has no heading" }
        shot = if section["url"]
          route = section.fetch("route") { raise Error, "#{heading.inspect} has a url but no route" }
          Shot.new(name: "s#{index + 1}", heading:, url: section["url"], route:, as: section["as"], steps: section["steps"], wait: section["wait"], alt: section["alt"], before: section["before"])
        end
        Section.new(heading:, text: section["text"], shot:)
      end

      new(intro: data["intro"], sections:)
    end

    def shots = sections.filter_map(&:shot)

    def body(head:)
      parts = sections.map { |section| [ "### #{section.heading}", section.text, section.shot&.table ].compact.join("\n\n") }
      [ HEADER, "After is served from #{head}.", intro, *parts ].compact.join("\n\n") + "\n"
    end
  end

  Shooter = Data.define(:tool, :dir) do
    def shoot(shot, sides, chromium:)
      plan = File.join(dir, "#{shot.name}.json")
      File.write(plan, JSON.pretty_generate(shot.plan(sides, chromium:)))
      # WHY: the tool runs each side's mint step, and `config/boot.rb` picks the export's own Gemfile only where BUNDLE_GEMFILE is unset.
      _out, err, status = Open3.capture3({ "BUNDLE_GEMFILE" => nil }, "node", tool, plan, dir)
      raise Error, "state #{shot.heading.inspect} could not be shot:\n#{err.strip}" unless status.success?
    end
  end

  class Run
    REMOTE = "origin".freeze

    def initialize(pr:, states:, checkout:, chromium:)
      @pr, @states, @checkout, @chromium = pr, states, checkout, chromium
      @out = File.join(checkout, "tmp/pr-screenshots", pr.to_s)
      @servers = []
    end

    def call
      tool = PrScreenshots.tool!
      comment = Comment.load(@states)
      head, base = shas
      refuse_unless_same_schema(base, head)
      key = File.join(@checkout, "config/master.key")
      raise Error, "#{key} is missing, and both exports need it." unless File.file?(key)

      shots = File.join(@out, "shots")
      FileUtils.rm_rf([ shots, export_dir("before"), export_dir("after") ])
      FileUtils.mkdir_p(shots)

      sides = { "before" => base, "after" => head }.map { |name, sha| export(name, sha, key) }
      sides.each { serve(it) }

      shooter = Shooter.new(tool:, dir: shots)
      comment.shots.each do |shot|
        shooter.shoot(shot, sides, chromium: @chromium)
        puts "shot #{shot.heading}"
      end

      File.write(File.join(shots, "comment.md"), comment.body(head:))
      post(File.join(shots, "comment.md"), comment.shots.flat_map(&:pngs).map { File.join(shots, it) })
    ensure
      @servers.each { stop(it) }
      FileUtils.rm_rf([ export_dir("before"), export_dir("after") ])
    end

    private
      # WHY: `gh pr view` can still name the previous head for some seconds after a push, so git answers instead, and the head is fetched alone because FETCH_HEAD names the first ref of a fetch.
      def shas
        base_ref = JSON.parse(run!("gh", "pr", "view", @pr.to_s, "--json", "baseRefName"))["baseRefName"]
        run!("git", "fetch", "--quiet", REMOTE, base_ref)
        run!("git", "fetch", "--quiet", REMOTE, "refs/pull/#{@pr}/head")
        head = run!("git", "rev-parse", "FETCH_HEAD").strip
        [ head, run!("git", "merge-base", "#{REMOTE}/#{base_ref}", head).strip ]
      end

      def refuse_unless_same_schema(base, head)
        return if system("git", "diff", "--quiet", base, head, "--", "db/schema.rb", chdir: @checkout)

        raise Error, "db/schema.rb differs between the merge base #{base[0, 7]} and the head #{head[0, 7]}, so Before cannot share the branch's development database."
      end

      def export_dir(name) = File.join(@out, name)

      def export(name, sha, key)
        dir = export_dir(name)
        FileUtils.mkdir_p(dir)
        tar = "#{dir}.tar"
        run!("git", "archive", "--output", tar, sha)
        run!("tar", "-xf", tar, "-C", dir)
        FileUtils.rm_f(tar)
        FileUtils.cp(key, File.join(dir, "config/master.key"))
        FileUtils.rm_rf(File.join(dir, "storage"))
        FileUtils.ln_s(File.join(@checkout, "storage"), File.join(dir, "storage"))

        unless system(env(dir), "bundle", "check", chdir: dir, out: File::NULL, err: File::NULL)
          raise Error, "`bundle check` fails in the #{name} export (#{sha[0, 7]}): its Gemfile.lock needs gems this machine does not have."
        end
        run!(env(dir), "bin/rails", "tailwindcss:build", chdir: dir)

        Side.new(name:, dir:, port: free_port)
      end

      # WHY: `config/boot.rb` sets BUNDLE_GEMFILE only when it is unset, so an inherited one would run an export against the checkout's gems.
      def env(dir) = { "BUNDLE_GEMFILE" => File.join(dir, "Gemfile"), "RAILS_ENV" => "development" }

      def free_port = TCPServer.open("127.0.0.1", 0) { it.addr[1] }

      def serve(side)
        log = File.join(@out, "#{side.name}.log")
        pid = Process.spawn(env(side.dir), "bin/rails", "server", "-b", "127.0.0.1", "-p", side.port.to_s, chdir: side.dir, pgroup: true, out: log, err: log)
        @servers << pid
        puts "#{side.name}: #{side.base}"

        300.times do
          raise Error, "the #{side.name} server exited before answering:\n#{File.readlines(log).last(20).join}" if Process.waitpid(pid, Process::WNOHANG)
          return if up?(side)

          sleep 0.2
        end
        raise Error, "the #{side.name} server did not answer /up within a minute; see #{log}"
      end

      def up?(side)
        Net::HTTP.get_response(URI("#{side.base}/up")).code == "200"
      rescue SystemCallError, IOError
        false
      end

      def stop(pid)
        Process.kill("TERM", -pid)
        50.times { return if Process.waitpid(pid, Process::WNOHANG); sleep 0.2 }
        Process.kill("KILL", -pid)
        Process.waitpid(pid)
      rescue Errno::ESRCH, Errno::ECHILD
        nil
      end

      def post(body_file, pngs)
        url = run!("gh", "pr", "comment", @pr.to_s, "--body-file", body_file, *pngs.flat_map { [ "--attach", it ] }).lines.last.to_s.strip
        id = url[/issuecomment-(\d+)/, 1] or raise Error, "gh pr comment printed no comment URL: #{url.inspect}"

        posted = comment_body(id)
        unless PrScreenshots.uploaded?(posted, pngs.size)
          rejected = File.join(@out, "rejected-#{id}.md")
          File.write(rejected, posted)
          delete(id)
          raise Error, "comment #{id} came back without every image uploaded, so it is saved to #{rejected} and deleted, and the earlier comment is kept."
        end

        login = run!("gh", "api", "user", "--jq", ".login").strip
        PrScreenshots.earlier(comments, login:, posted: id).each do |earlier|
          replaced = File.join(@out, "replaced-#{earlier}.md")
          File.write(replaced, comment_body(earlier))
          delete(earlier)
          puts "replaced #{earlier}, saved to #{replaced}"
        end

        left = PrScreenshots.earlier(comments, login:, posted: id)
        raise Error, "comment #{id} is posted, but #{left.join(", ")} still carry the screenshots header" if left.any?

        puts url
      end

      def comment_body(id) = run!("gh", "api", "repos/{owner}/{repo}/issues/comments/#{id}", "--jq", ".body")

      def delete(id) = run!("gh", "api", "-X", "DELETE", "repos/{owner}/{repo}/issues/comments/#{id}")

      def comments
        run!("gh", "api", "--paginate", "repos/{owner}/{repo}/issues/#{@pr}/comments", "--jq", ".[] | {id, login: .user.login, body}").lines.map { JSON.parse(it) }
      end

      def run!(*args, **options)
        out, err, status = Open3.capture3(*args, **{ chdir: @checkout }.merge(options))
        raise Error, "#{args.grep(String).first(3).join(" ")} failed:\n#{err.strip}" unless status.success?

        out
      end
  end
end
