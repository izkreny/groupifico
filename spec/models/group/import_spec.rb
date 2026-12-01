require "rails_helper"

RSpec.describe Group::Import do
  # WHY: a let, because every example starts from the same smallest valid file, whose one member is the owner, and changes one thing in it.
  let(:file) { JSON.parse(file_fixture("group_import.json").read) }

  def import(data) = described_class.new(data.to_json)

  def member(email) = Member.find_by!(user: User.find_by!(email:))

  def history(email) = member(email).status_changes.order(:starts_on).pluck(:status, :starts_on)

  # WHY: GHI-478 AC1.
  it "makes each member's status history rows their status history, the first row's date the day they joined" do
    import(file).save

    expect(history("ana@example.com")).to eq [ [ "active", Date.new(2019, 1, 8) ], [ "paused", Date.new(2021, 9, 1) ], [ "active", Date.new(2022, 3, 1) ] ]
  end

  # WHY: GHI-478 AC1. A member page's "Joined" reads the membership's `created_at`.
  it "dates each membership from the first row, the day they joined" do
    import(file).save

    expect(member("ana@example.com").created_at).to eq Time.zone.local(2019, 1, 8)
  end

  # WHY: GHI-478 AC2. A member who joins in an app gets a first change dated that day, which an imported member must not.
  it "adds no change dated the import day beside the file's rows" do
    travel_to Date.new(2026, 6, 1)

    import(file).save

    expect(Member::StatusChange.where(starts_on: Date.new(2026, 6, 1))).to be_empty
  end

  # WHY: GHI-478 AC3. The rows are listed out of date order, so the latest is the one with the latest date.
  it "leaves a member in the status of their latest row" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "paused", "starts_on" => "2021-02-01" }, { "status" => "active", "starts_on" => "2020-01-13" } ] }

    import(file).save

    expect(member("iva@example.com")).to be_paused
  end

  # WHY: GHI-478 AC4.
  it "merges consecutive rows of one status into one change keeping the earliest date" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [
      { "status" => "active", "starts_on" => "2019-01-08" }, { "status" => "active", "starts_on" => "2020-01-13" }, { "status" => "inactive", "starts_on" => "2021-02-01" }
    ] }

    import(file).save

    expect(history("iva@example.com")).to eq [ [ "active", Date.new(2019, 1, 8) ], [ "inactive", Date.new(2021, 2, 1) ] ]
  end

  # WHY: GHI-478 AC7.
  it "sends no email and queues no job" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-01-13" }, { "status" => "inactive", "starts_on" => "2021-02-01" } ] }

    expect { import(file).save }.not_to have_enqueued_job
    expect(ActionMailer::Base.deliveries).to be_empty
  end

  # WHY: GHI-478 AC8. The owner is listed after a member whose changes name them, so they are found by role rather than by place.
  it "records the file's first active owner as having made every change" do
    file["members"].unshift({ "email" => "iva@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-01-13" }, { "status" => "paused", "starts_on" => "2021-02-01" } ] })

    import(file).save

    expect(Member::StatusChange.distinct.pluck(:updater_id)).to eq [ member("ana@example.com").id ]
  end

  # WHY: GHI-478 AC8 and N4. A move through `change_status` would refuse the group's only owner leaving `active`.
  it "imports a sole owner's past inactive spell" do
    file["members"][0]["status_history"][1]["status"] = "inactive"

    expect(import(file).save).to be(true)
    expect(history("ana@example.com")).to eq [ [ "active", Date.new(2019, 1, 8) ], [ "inactive", Date.new(2021, 9, 1) ], [ "active", Date.new(2022, 3, 1) ] ]
  end

  # WHY: GHI-478 AC9.
  it "creates the group with the file's name, type, description and address" do
    file["group"]["description"] = "Mješoviti zbor."

    import(file).save

    expect(Group.sole).to have_attributes(name: "Zbor", group_type: "choir", description: "Mješoviti zbor.")
    expect(Group.sole.address).to have_attributes(name: "Hall", street_name: "Ilica", building_number: "1", city: "Zagreb", postal_code: "10000", country_code: "HR", latitude: 45.81, longitude: 15.97)
  end

  # WHY: GHI-478 AC9.
  it "refuses a file naming a group that already exists" do
    create(:group, name: "Zbor")
    import = import(file)

    expect { import.save }.not_to change(Member, :count)
    expect(import.errors).to eq [ "value at `/group/name` names a group that already exists" ]
  end

  # WHY: GHI-478 AC10.
  it "creates an account no email holds with the file's profile" do
    import(file).save

    expect(User.find_by!(email: "ana@example.com").profile).to have_attributes(first_name: "Ana", last_name: "Horvat", mobile_phone: "+385911111111")
  end

  # WHY: GHI-478 AC10.
  it "fills only the blank profile fields of an account that already exists" do
    create(:user, :not_set_up, email: "ana@example.com").profile.update!(first_name: "Anica")

    import(file).save

    expect(member("ana@example.com").profile).to have_attributes(first_name: "Anica", last_name: "Horvat", mobile_phone: "+385911111111")
  end

  # WHY: GHI-478 AC11. `spec/requests/groups_spec.rb` sends a member whose profile is not set up to the profile form.
  it "imports a member with only an email, leaving their profile to complete" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-01-13" } ] }

    expect(import(file).save).to be(true)
    expect(member("iva@example.com").profile).not_to be_setup
  end

  # WHY: GHI-478 AC12.
  it "gives each member exactly the roles the file gives them" do
    file["members"] << { "email" => "iva@example.com", "roles" => %w[ administrator events_administrator ], "status_history" => [ { "status" => "active", "starts_on" => "2020-01-13" } ] }

    import(file).save

    expect(member("iva@example.com").roles.pluck(:name)).to contain_exactly("administrator", "events_administrator")
    expect(member("ana@example.com").roles.pluck(:name)).to contain_exactly("owner")
  end

  # WHY: GHI-478 AC13.
  it "refuses a file that fails the schema check before writing anything" do
    file["format"] = 2
    import = import(file)

    expect { import.save }.not_to change(Group, :count)
    expect(import.errors).to contain_exactly(a_string_including("`/format`"))
  end

  # WHY: GHI-478 AC13. The second member's mobile belongs to another account, which only the save finds out, after the group and the first member are written.
  it "leaves no group, member or new user behind when a member is refused, naming the member" do
    create(:user).profile.update!(mobile_phone: "+385922222222")
    file["members"] << { "email" => "iva@example.com", "mobile_phone" => "+385922222222", "status_history" => [ { "status" => "active", "starts_on" => "2020-01-13" } ] }
    import = import(file)

    expect { import.save }.not_to change(User, :count)
    expect([ Group.count, Member.count ]).to eq [ 0, 0 ]
    expect(import.errors).to eq [ "value at `/members/1` is refused: Mobile phone has already been taken" ]
  end
end
