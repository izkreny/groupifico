require "rails_helper"
require "rake"

RSpec.describe "groups:import", type: :task do
  before { Rails.application.load_tasks unless Rake::Task.task_defined?("groups:import") }

  def run_task(input)
    allow($stdin).to receive(:read).and_return(input)

    task = Rake::Task["groups:import"]
    task.reenable
    task.invoke
  end

  it "creates the group read from standard input and says what it imported" do
    expect { run_task(file_fixture("group_import.json").read) }.to output("Imported Zbor with 1 member.\n").to_stdout

    expect(Group.sole.name).to eq "Zbor"
  end

  it "prints every error and aborts, having written nothing" do
    create(:group, name: "Zbor")

    expect {
      expect { expect { run_task(file_fixture("group_import.json").read) }.to raise_error(SystemExit) }
        .to output("value at `/group/name` names a group that already exists\n").to_stdout
    }.to output("Nothing was imported: fix the errors above and run it again.\n").to_stderr
    expect(Member.count).to eq 0
  end
end
