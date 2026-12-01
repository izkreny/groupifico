require "rails_helper"
require "rake"

RSpec.describe "groups:check", type: :task do
  before { Rails.application.load_tasks unless Rake::Task.task_defined?("groups:check") }

  def run_task(input)
    allow($stdin).to receive(:read).and_return(input)

    task = Rake::Task["groups:check"]
    task.reenable
    task.invoke
  end

  # WHY: GHI-571 AC2.
  it "prints that a file following the format is valid, writing nothing" do
    expect { expect { run_task(file_fixture("group_import.json").read) }.to output("Valid.\n").to_stdout }
      .not_to change { [ Group.count, Member.count, User.count, Event.count, Address.count ] }
  end

  # WHY: GHI-571 AC3.
  it "prints every error with its JSON pointer and aborts" do
    file = JSON.parse(file_fixture("group_import.json").read)
    file["format"] = 2
    file["group"]["name"] = ""

    expect {
      expect { expect { run_task(file.to_json) }.to raise_error(SystemExit) }
        .to output(a_string_including("`/format`").and(a_string_including("`/group/name`"))).to_stdout
    }.to output("Not valid: fix the errors above and check it again.\n").to_stderr
  end

  # WHY: GHI-571 AC4.
  it "prints the parser's line for text that is not JSON and aborts" do
    expect {
      expect { expect { run_task(%({\n  "format": 1,\n}\n)) }.to raise_error(SystemExit) }.to output(a_string_including("line 3")).to_stdout
    }.to output("Not valid: fix the errors above and check it again.\n").to_stderr
  end

  # WHY: GHI-571 AC4.
  it "prints the line of a file that is not UTF-8 and aborts" do
    text = file_fixture("group_import.json").read.b.sub("Horvat", "Babi\xE8".b).force_encoding(Encoding::UTF_8)

    expect {
      expect { expect { run_task(text) }.to raise_error(SystemExit) }.to output("the file is not UTF-8 text, at line 11\n").to_stdout
    }.to output("Not valid: fix the errors above and check it again.\n").to_stderr
  end
end
