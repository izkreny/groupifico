require "rails_helper"
require "rake"

RSpec.describe "members:rekey", type: :task do
  before { Rails.application.load_tasks unless Rake::Task.task_defined?("members:rekey") }

  def run_task
    task = Rake::Task["members:rekey"]
    task.reenable
    task.invoke
  end

  # WHY: GHI-614 AC4.
  it "keys every member that has none, putting them in their place on the list" do
    group  = create(:group)
    zuzul  = create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Žužul"))
    create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Zorić"))
    cvitan = create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Cvitan"))
    zuzul.update_columns(sort_key: nil, sort_key_icu_version: nil)
    cvitan.update_columns(sort_key: nil, sort_key_icu_version: nil)

    expect { run_task }.to output("Re-keyed 2 members.\n").to_stdout

    expect(Member.where(group:).alphabetically.preloaded.map(&:full_name)).to eq [ "Ana Cvitan", "Ana Zorić", "Ana Žužul" ]
  end

  it "re-keys a member whose key another ICU version made" do
    member = create(:member)
    member.update_columns(sort_key_icu_version: "76.1")

    expect { run_task }.to output("Re-keyed 1 member.\n").to_stdout

    expect(member.reload.sort_key_icu_version).to eq ICU::Lib.version.to_s
  end

  # WHY: GHI-614 AC4.
  it "changes nothing when run a second time" do
    member = create(:member)
    create(:member)
    member.update_columns(sort_key: nil, sort_key_icu_version: nil)
    expect { run_task }.to output("Re-keyed 1 member.\n").to_stdout

    expect { run_task }.to output("Re-keyed 0 members.\n").to_stdout
  end
end
