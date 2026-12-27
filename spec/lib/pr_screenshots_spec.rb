require "rails_helper"

RSpec.describe PrScreenshots do
  let(:dir) { Dir.mktmpdir }
  let(:sides) do
    [
      PrScreenshots::Side.new(name: "before", dir: "/exports/before", port: 4001),
      PrScreenshots::Side.new(name: "after", dir: "/exports/after", port: 4002)
    ]
  end
  let(:comment) do
    path = File.join(dir, "states.yml")
    File.write(path, <<~YAML)
      intro: Seen as an owner, on the development data.
      sections:
        - heading: AC1, AC3 - the dialog opens
          text: The dialog asks before it cancels.
          as: owner@example.com
          url: /groups/1/events/2
          route: /groups/:group_id/events/:id
          steps: [ { click: "#cancel" } ]
          wait: dialog[open]
          alt: { before: no dialog, after: the dialog }
        - heading: AC2 - the sign-in page
          url: /session/new
          route: /session/new
        - heading: AC4 - the new screen
          as: owner@example.com
          url: /groups/1/history
          route: /groups/:id/history
          before: No such screen before this branch.
        - heading: AC5 - members who may not cancel
          text: An absence, proven by `spec/requests/events_spec.rb`.
    YAML
    PrScreenshots::Comment.load(path)
  end

  after { FileUtils.remove_entry(dir) }

  def plan(heading) = comment.shots.find { it.heading == heading }.plan(sides, chromium: "/usr/bin/chromium")

  describe "a state's capture plan" do
    # WHY: GHI-548 AC1.
    it "shoots both sides at 1280×800 and 390×844 in the light theme" do
      plan = plan("AC1, AC3 - the dialog opens")

      expect(plan).to include(colorScheme: "light", sizes: { "desktop" => [ 1280, 800 ], "phone" => [ 390, 844 ] })
      expect(plan[:shots]).to eq [ { name: "s1", contexts: %w[ before after ], url: "/groups/1/events/2", steps: [ { "click" => "#cancel" } ], wait: "dialog[open]" } ]
    end

    # WHY: GHI-548 AC3.
    it "signs each side in with a link minted in that side's own export, for that side's port" do
      contexts = plan("AC1, AC3 - the dialog opens")[:contexts]

      expect(contexts.transform_values { it[:base] }).to eq("before" => "http://127.0.0.1:4001", "after" => "http://127.0.0.1:4002")
      expect(contexts.transform_values { it[:steps].first[:goto] }).to eq(
        "before" => { cmd: [ "bin/rails", "runner", PrScreenshots::MINT, "owner@example.com", "4001" ], cwd: "/exports/before" },
        "after" => { cmd: [ "bin/rails", "runner", PrScreenshots::MINT, "owner@example.com", "4002" ], cwd: "/exports/after" }
      )
      expect(contexts.values.map { it[:steps].drop(1) }.uniq).to eq [ [ { click: "form[action='/sign_in'] button" }, { waitPathNot: "/sign_in" } ] ]
    end

    # WHY: GHI-548 AC4.
    it "removes the development-only picker before every shot" do
      expect(plan("AC2 - the sign-in page")[:remove]).to eq [ "[data-picker]" ]
    end

    it "gives a signed-out state's contexts no steps" do
      expect(plan("AC2 - the sign-in page")[:contexts].values.map { it[:steps] }).to eq [ [], [] ]
    end

    it "shoots only After for a state the merge base did not have" do
      plan = plan("AC4 - the new screen")

      expect(plan[:contexts].keys).to eq %w[ after ]
      expect(plan[:shots].sole[:contexts]).to eq %w[ after ]
    end
  end

  describe "the comment" do
    let(:body) { comment.body(head: "6d148a6c0f1b2e3d4a5968778695a4b3c2d1e0f9") }

    # WHY: GHI-666 AC2.
    it "names the head After was served from, in full so that GitHub links it" do
      expect(body).to include "\n\nAfter is served from 6d148a6c0f1b2e3d4a5968778695a4b3c2d1e0f9.\n\n"
    end

    it "opens with the disclaimer and the via line, then the head, then the intro, then the sections in order" do
      expect(body).to start_with "> 🤖 Written by AI --- read/modified by izkreny! 🤓\n>\n> via `bin/pr-screenshots`, screenshots per criterion\n\nAfter is served from 6d148a6c0f1b2e3d4a5968778695a4b3c2d1e0f9.\n\nSeen as an owner, on the development data.\n\n### AC1, AC3 - the dialog opens\n\n"
    end

    it "draws a shot state as a Before/After table of local images, each over its route path" do
      expect(body).to include <<~MARKDOWN
        | | Before | After |
        | --- | --- | --- |
        | Desktop | ![Before, desktop: no dialog](./s1-before-desktop.png)<br>`/groups/:group_id/events/:id` | ![After, desktop: the dialog](./s1-after-desktop.png)<br>`/groups/:group_id/events/:id` |
        | Phone | ![Before, phone: no dialog](./s1-before-phone.png)<br>`/groups/:group_id/events/:id` | ![After, phone: the dialog](./s1-after-phone.png)<br>`/groups/:group_id/events/:id` |
      MARKDOWN
    end

    it "names each image by its side and size where the state gives no alt text" do
      expect(body).to include "| Desktop | ![Before, desktop](./s2-before-desktop.png)<br>`/session/new` | ![After, desktop](./s2-after-desktop.png)<br>`/session/new` |"
    end

    it "puts a state's before text in the Before cell instead of an image" do
      expect(body).to include "| Phone | No such screen before this branch. | ![After, phone](./s3-after-phone.png)<br>`/groups/:id/history` |"
    end

    it "draws a section's text under its heading, and a section without a url as prose alone" do
      expect(body).to include("### AC1, AC3 - the dialog opens\n\nThe dialog asks before it cancels.\n\n| |")
        .and end_with("### AC5 - members who may not cancel\n\nAn absence, proven by `spec/requests/events_spec.rb`.\n")
    end

    it "attaches exactly the images its references name" do
      expect(comment.shots.flat_map(&:pngs)).to eq %w[
        s1-before-desktop.png s1-after-desktop.png s1-before-phone.png s1-after-phone.png
        s2-before-desktop.png s2-after-desktop.png s2-before-phone.png s2-after-phone.png
        s3-after-desktop.png s3-after-phone.png
      ]
    end
  end

  describe ".earlier" do
    # WHY: GHI-548 AC6.
    it "picks only the comments this script posted under the login, never the one just posted" do
      header = "> 🤖 Written by AI --- read/modified by izkreny! 🤓\n>\n> via `bin/pr-screenshots`, screenshots per criterion\n\nBefore is"
      comments = [
        { "id" => 1, "login" => "izkreny", "body" => header },
        { "id" => 2, "login" => "izkreny", "body" => "The last run left `via \\`bin/pr-screenshots\\`, screenshots per criterion` behind.\n\n#{header}" },
        { "id" => 3, "login" => "mentor", "body" => header },
        { "id" => 4, "login" => "izkreny", "body" => header }
      ]

      expect(described_class.earlier(comments, login: "izkreny", posted: "4")).to eq %w[ 1 ]
    end

    # WHY: GHI-548 AC6.
    it "picks one of its own comments that GitHub returns with CRLF line endings" do
      crlf = "> 🤖 Written by AI --- read/modified by izkreny! 🤓\r\n>\r\n> via `bin/pr-screenshots`, screenshots per criterion\r\n\r\nBefore is"

      expect(described_class.earlier([ { "id" => 5, "login" => "izkreny", "body" => crlf } ], login: "izkreny", posted: "6")).to eq %w[ 5 ]
    end
  end

  describe ".uploaded?" do
    let(:uploaded) { "![Before, desktop](https://github.com/user-attachments/assets/a)<br>`/` | ![After, desktop](https://github.com/user-attachments/assets/b)<br>`/`" }

    # WHY: GHI-548 AC5.
    it "accepts a body whose every image was uploaded" do
      expect(described_class.uploaded?(uploaded, 2)).to be true
    end

    it "refuses a body still carrying a local reference" do
      expect(described_class.uploaded?("#{uploaded} | ![Before, phone](./s1-before-phone.png)", 2)).to be false
    end

    it "refuses a body with fewer uploads than images" do
      expect(described_class.uploaded?(uploaded, 3)).to be false
    end
  end

  describe ".tool!" do
    around do |example|
      original = ENV.fetch("CAPTURE_PATH", nil)
      example.run
      ENV["CAPTURE_PATH"] = original
    end

    # WHY: GHI-548 AC8.
    it "refuses, naming the variable, when CAPTURE_PATH is unset" do
      ENV.delete("CAPTURE_PATH")

      expect { described_class.tool! }.to raise_error(PrScreenshots::Error, /CAPTURE_PATH is not set/)
    end

    it "refuses a CAPTURE_PATH that names no file" do
      ENV["CAPTURE_PATH"] = File.join(dir, "nothing.mjs")

      expect { described_class.tool! }.to raise_error(PrScreenshots::Error, /CAPTURE_PATH is set to .*nothing\.mjs/)
    end
  end

  describe PrScreenshots::Shooter do
    # WHY: GHI-548 AC7.
    it "names the state that could not be shot, with the tool's own message" do
      tool = File.join(dir, "tool.mjs")
      File.write(tool, %(process.stderr.write("timed out waiting for #missing\\n"); process.exit(1);\n))
      shooter = described_class.new(tool:, dir:)

      expect { shooter.shoot(comment.shots.find { it.heading == "AC1, AC3 - the dialog opens" }, sides, chromium: "/usr/bin/chromium") }
        .to raise_error(PrScreenshots::Error, %(state "AC1, AC3 - the dialog opens" could not be shot:\ntimed out waiting for #missing))
    end

    context "when the caller carries a BUNDLE_GEMFILE" do
      around do |example|
        original = ENV.fetch("BUNDLE_GEMFILE", nil)
        ENV["BUNDLE_GEMFILE"] = "/checkout/Gemfile"
        example.run
        ENV["BUNDLE_GEMFILE"] = original
      end

      # WHY: GHI-548 AC3.
      it "runs the tool without it, so each side's mint step boots on its own export's gems" do
        tool = File.join(dir, "tool.mjs")
        File.write(tool, %(process.stderr.write(`BUNDLE_GEMFILE=${process.env.BUNDLE_GEMFILE ?? "unset"}`); process.exit(1);\n))
        shooter = described_class.new(tool:, dir:)

        expect { shooter.shoot(comment.shots.find { it.heading == "AC2 - the sign-in page" }, sides, chromium: "/usr/bin/chromium") }
          .to raise_error(PrScreenshots::Error, /BUNDLE_GEMFILE=unset\z/)
      end
    end
  end

  describe PrScreenshots::Run do
    around do |example|
      original = ENV.to_h.slice("CAPTURE_PATH", "PATH")
      ENV["CAPTURE_PATH"] = __FILE__
      ENV["PATH"] = "#{dir}/bin:#{original["PATH"]}"
      example.run
      ENV["CAPTURE_PATH"] = original["CAPTURE_PATH"]
      ENV["PATH"] = original["PATH"]
    end

    def git(*args)
      out, status = Open3.capture2e({ "GIT_CONFIG_GLOBAL" => File::NULL }, "git", "-c", "user.name=Spec", "-c", "user.email=spec@example.com", *args, chdir: dir)
      raise out unless status.success?

      out.strip
    end

    def create_repositories
      FileUtils.mkdir_p([ "#{dir}/bin", "#{dir}/work/db", "#{dir}/work/config" ])
      FileUtils.touch("#{dir}/work/config/.keep")
      git("init", "--quiet", "--bare", "origin.git")
      git("init", "--quiet", "work")
    end

    def push_schema(version, to:)
      File.write(File.join(dir, "work/db/schema.rb"), "version: #{version}")
      git("-C", "work", "add", ".")
      git("-C", "work", "commit", "--quiet", "--allow-empty", "--message", "schema #{version}")
      git("-C", "work", "push", "--quiet", "../origin.git", "HEAD:#{to}")
      git("-C", "work", "rev-parse", "HEAD")
    end

    def run_while_gh_names(head)
      git("clone", "--quiet", "--branch", "main", "origin.git", "checkout")
      File.write("#{dir}/bin/gh", %(#!/bin/sh\necho '{"headRefOid":"#{head}","baseRefName":"main"}'\n), perm: 0o755)
      File.write("#{dir}/states.yml", "sections: []")
      described_class.new(pr: 1, states: "#{dir}/states.yml", checkout: "#{dir}/checkout", chromium: "/usr/bin/chromium")
    end

    # WHY: GHI-666 AC1. The schema differs in every commit because `call` then refuses before it serves anything, and its message names the two commits it was about to serve.
    it "serves After from the pushed head while gh still answers with the previous one" do
      create_repositories
      base = push_schema(1, to: "refs/heads/main")
      previous = push_schema(2, to: "refs/pull/1/head")
      pushed = push_schema(3, to: "refs/pull/1/head")

      expect { run_while_gh_names(previous).call }.to raise_error(PrScreenshots::Error, /the merge base #{base[0, 7]} and the head #{pushed[0, 7]},/)
    end

    # WHY: GHI-666 AC2. The throwaway commits carry no Gemfile, so `call` stops at the first export's `bundle check`, after it has written the comment and before it starts a server.
    it "writes the comment it will post with the pushed head in it" do
      create_repositories
      push_schema(1, to: "refs/heads/main")
      previous = push_schema(1, to: "refs/pull/1/head")
      pushed = push_schema(1, to: "refs/pull/1/head")
      run = run_while_gh_names(previous)
      File.write("#{dir}/checkout/config/master.key", "key")

      expect { run.call }.to raise_error(PrScreenshots::Error, /`bundle check` fails in the before export/)
      expect(File.read("#{dir}/checkout/tmp/pr-screenshots/1/shots/comment.md")).to include "After is served from #{pushed}."
    end
  end
end
