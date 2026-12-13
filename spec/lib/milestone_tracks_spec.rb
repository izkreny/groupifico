require "rails_helper"
require "open3"

RSpec.describe MilestoneTracks do
  let(:description) do
    <<~MARKDOWN
      Intro that mentions #68.

      ## Track 1: members
      - [ ] 1. #68 first issue
      - [ ] 2. #686 second issue (after #68)
      - [x] 3. #70 third issue

      ## Track 2: events
      - [ ] 1. #71 fourth issue
    MARKDOWN
  end

  def issue(number, closed:, title: "issue #{number}")
    MilestoneTracks::Issue.new(number:, title:, state: closed ? "closed" : "open")
  end

  describe MilestoneTracks::Description do
    # WHY: GHI-689 AC1.
    it "ticks a closed issue's line and leaves every other line as it was" do
      issues = [ issue(68, closed: true), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false) ]

      expect(described_class.new(description).reconcile(issues)).to eq description.sub("- [ ] 1. #68", "- [x] 1. #68")
    end

    # WHY: GHI-689 AC2.
    it "unticks a reopened issue's line" do
      issues = [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: false), issue(71, closed: false) ]

      expect(described_class.new(description).reconcile(issues)).to eq description.sub("- [x] 3. #70", "- [ ] 3. #70")
    end

    # WHY: GHI-689 AC3.
    it "adds a closed issue with no line under the done section, numbered after its last item" do
      text = "#{description}\n## Done outside the tracks\n- [x] 1. #50 earlier work\n"
      issues = [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false), issue(99, closed: true, title: "later work") ]

      expect(described_class.new(text).reconcile(issues)).to eq "#{description}\n## Done outside the tracks\n- [x] 1. #50 earlier work\n- [x] 2. #99 later work\n"
    end

    # WHY: GHI-689 AC3.
    it "finds the done section when its heading carries trailing whitespace" do
      text = "#{description}\n## Done outside the tracks \n- [x] 1. #50 earlier work\n"
      issues = [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false), issue(99, closed: true, title: "later work") ]

      expect(described_class.new(text).reconcile(issues)).to eq "#{text}- [x] 2. #99 later work\n"
    end

    # WHY: GHI-689 AC3.
    it "starts the done section at the end when the description has none" do
      issues = [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false), issue(99, closed: true, title: "later work") ]

      expect(described_class.new(description).reconcile(issues)).to eq "#{description}\n## Done outside the tracks\n- [x] 1. #99 later work\n"
    end

    # WHY: GHI-689 AC4.
    it "changes nothing in a description with no tracks" do
      text = "- [ ] 1. #68 first issue\n"

      expect(described_class.new(text).reconcile([ issue(68, closed: true), issue(99, closed: true) ])).to eq text
    end

    # WHY: GHI-689 AC5.
    it "ticks every closed issue in one run" do
      issues = [ issue(68, closed: true), issue(686, closed: true), issue(70, closed: true), issue(71, closed: true) ]

      expect(described_class.new(description).reconcile(issues)).to eq description.gsub("- [ ]", "- [x]")
    end

    it "keeps the line endings of a description saved from the web form" do
      text = description.gsub("\n", "\r\n")
      issues = [ issue(68, closed: true), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false), issue(99, closed: true, title: "later work") ]

      expect(described_class.new(text).reconcile(issues)).to eq "#{text.sub("- [ ] 1. #68", "- [x] 1. #68")}\r\n## Done outside the tracks\r\n- [x] 1. #99 later work\r\n"
    end

    it "leaves a description that ended without a newline still ending without one" do
      text = description.chomp
      issues = [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false), issue(99, closed: true, title: "later work") ]

      expect(described_class.new(text).reconcile(issues)).to eq "#{description}\n## Done outside the tracks\n- [x] 1. #99 later work"
    end

    it "starts the done section on lines of its own under a description of one line" do
      expect(described_class.new("## Track 1: members").reconcile([ issue(99, closed: true, title: "later work") ])).to eq "## Track 1: members\n\n## Done outside the tracks\n- [x] 1. #99 later work"
    end

    it "reads a description that mixes line endings line by line" do
      text = "Intro.\n\n## Track 1: members\r\n- [ ] 1. #68 first issue\n- [ ] 2. #70 second issue\n"

      expect(described_class.new(text).reconcile([ issue(68, closed: false), issue(70, closed: true) ])).to eq text.sub("- [ ] 2. #70", "- [x] 2. #70")
    end
  end

  describe "bin/milestone-tracks" do
    def run_script(milestone:, issues:, pull_requests: [])
      Dir.mktmpdir do |dir|
        rows = issues.map { { number: it.number, title: it.title, state: it.state, body: "" } } + pull_requests
        File.write(File.join(dir, "milestone.json"), JSON.generate(description:))
        File.write(File.join(dir, "issues.json"), JSON.generate([ rows ]))
        File.write(File.join(dir, "gh"), <<~SH)
          #!/bin/sh
          echo "$1 $2 $3" >> "#{dir}/calls"
          for argument; do case "$argument" in description=*) printf '%s' "${argument#description=}" > "#{dir}/patched";; esac; done
          case "$*" in
            *PATCH*) echo '{}' ;;
            *issues*) cat "#{dir}/issues.json" ;;
            *) cat "#{dir}/milestone.json" ;;
          esac
        SH
        File.chmod(0o755, File.join(dir, "gh"))

        env = { "PATH" => "#{dir}:#{ENV.fetch("PATH")}", "MILESTONE" => milestone, "GITHUB_REPOSITORY" => "owner/repo" }
        _output, status = Open3.capture2e(env, Rails.root.join("bin/milestone-tracks").to_s)
        yield status, File.exist?(File.join(dir, "calls")) ? File.readlines(File.join(dir, "calls"), chomp: true) : [], File.exist?(File.join(dir, "patched")) && File.read(File.join(dir, "patched"))
      end
    end

    # WHY: GHI-689 AC1.
    it "writes the ticked description back to the milestone, leaving out the pull requests it lists" do
      pull_request = { number: 500, title: "a pull request", state: "closed", pull_request: { url: "https://api.github.com/repos/owner/repo/pulls/500" } }

      run_script(milestone: "5", issues: [ issue(68, closed: true), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false) ], pull_requests: [ pull_request ]) do |status, calls, patched|
        expect(status).to be_success
        expect(calls.last).to eq "api --method PATCH"
        expect(patched).to eq description.sub("- [ ] 1. #68", "- [x] 1. #68")
      end
    end

    # WHY: GHI-689 AC4.
    it "writes nothing when every box already matches its issue" do
      run_script(milestone: "5", issues: [ issue(68, closed: false), issue(686, closed: false), issue(70, closed: true), issue(71, closed: false) ]) do |status, calls, patched|
        expect(status).to be_success
        expect(calls).not_to include "api --method PATCH"
        expect(patched).to be false
      end
    end

    # WHY: GHI-689 AC4.
    it "calls nothing for an issue with no milestone" do
      run_script(milestone: "", issues: []) do |status, calls, _patched|
        expect(status).to be_success
        expect(calls).to be_empty
      end
    end
  end

  describe ".github/workflows/milestone-tracks.yml" do
    let(:workflow) { YAML.safe_load_file(Rails.root.join(".github/workflows/milestone-tracks.yml")) }

    # WHY: GHI-689 AC1 and AC2.
    it "runs when an issue closes or reopens" do
      # WHY: YAML 1.1 reads the bare key `on` as `true`, and GitHub reads it as the trigger.
      expect(workflow.fetch(true)).to eq("issues" => { "types" => %w[ closed reopened ] })
    end

    # WHY: GHI-689 AC1 and AC2.
    it "lets the token write the milestone" do
      expect(workflow.fetch("permissions")).to eq("contents" => "read", "issues" => "write")
    end

    # WHY: GHI-689 AC5.
    it "queues every run for one milestone instead of cancelling the ones waiting" do
      expect(workflow.fetch("concurrency")).to eq("group" => "milestone-tracks-${{ github.event.issue.milestone.number }}", "queue" => "max")
    end
  end
end
