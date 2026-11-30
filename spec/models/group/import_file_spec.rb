require "rails_helper"

RSpec.describe Group::ImportFile do
  # WHY: a let, because every example starts from the same smallest valid file and changes one thing in it.
  let(:file) { JSON.parse(file_fixture("group_import.json").read) }

  def pointers(data) = described_class.new(data.to_json).errors.map(&:pointer)

  it "describes the format in a schema valid under draft 2020-12" do
    expect(JSONSchemer.validate_schema(JSON.parse(described_class::SCHEMA.read)).to_a).to be_empty
  end

  # WHY: GHI-571 N1.
  it "accepts a file that follows the format" do
    expect(described_class.new(file.to_json)).to be_valid
  end

  # WHY: GHI-571 AC1.
  it "refuses a format version it does not know" do
    file["format"] = 2

    expect(pointers(file)).to contain_exactly("/format")
  end

  # WHY: GHI-571 AC5.
  it "accepts a member with nothing but an email and a status history" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "inactive", "starts_on" => "2020-02-11" } ] }

    expect(pointers(file)).to be_empty
  end

  # WHY: GHI-571 AC6.
  it "refuses a status, category or role the app does not know" do
    file["members"][0]["status_history"][0]["status"] = "invited"
    file["members"][0]["roles"] = [ "conductor" ]
    file["events"][0]["status"] = "postponed"
    file["events"][0]["category"] = "concert"
    file["events"][0]["registrations"][0]["status"] = "attending"

    expect(pointers(file)).to contain_exactly(
      "/members/0/status_history/0/status", "/members/0/roles/0", "/events/0/status", "/events/0/category", "/events/0/registrations/0/status"
    )
  end

  # WHY: GHI-571 AC6. The app's own lists define what it knows, so they are the specification the schema's copies are held to.
  it "lists the same group types and roles as the app" do
    schema = JSON.parse(described_class::SCHEMA.read)

    lists = {
      group_types: schema.dig("properties", "group", "properties", "group_type", "enum"),
      roles: schema.dig("properties", "members", "items", "properties", "roles", "items", "enum")
    }

    expect(lists).to eq(group_types: Group.group_types.keys, roles: Role::NAMES)
  end

  # WHY: GHI-571 AC6. The app's own lists define what it knows, so they are the specification the schema's copies are held to.
  it "lists the same event statuses, categories and registration statuses as the app" do
    event = JSON.parse(described_class::SCHEMA.read).dig("properties", "events", "items", "properties")

    lists = {
      statuses: event.dig("status", "enum"),
      categories: event.dig("category", "enum"),
      registration_statuses: event.dig("registrations", "items", "properties", "status", "enum")
    }

    expect(lists).to eq(statuses: Event.statuses.keys, categories: Event.categories.keys, registration_statuses: Registration.statuses.keys)
  end

  # WHY: GHI-571 AC7.
  it "refuses an event time without its UTC offset" do
    file["events"][0]["starts_at"] = "2023-03-18T19:00:00"

    expect(pointers(file)).to contain_exactly("/events/0/starts_at")
  end

  # WHY: GHI-571 AC3.
  it "names every error with the JSON pointer of the value at fault" do
    file["members"][0]["email"] = "not-an-address"
    file["events"][0].delete("ends_at")

    expect(described_class.new(file.to_json).errors).to contain_exactly(
      have_attributes(pointer: "/members/0/email", message: a_string_including("/members/0/email")),
      have_attributes(pointer: "/events/0", message: a_string_including("ends_at"))
    )
  end

  # WHY: GHI-571 AC4.
  it "refuses text that is not JSON with the parser's message, naming the line" do
    errors = described_class.new(%({\n  "format": 1,\n}\n)).errors

    expect(errors).to contain_exactly(have_attributes(pointer: nil, message: a_string_including("line 3")))
  end

  # WHY: GHI-571 N1. Only a member's email is required, so a misspelt optional key must fail rather than be dropped.
  it "refuses a key the format does not name" do
    file["members"][0]["frist_name"] = "Ana"

    expect(pointers(file)).to contain_exactly("/members/0/frist_name")
  end

  # WHY: GHI-571 N4.
  it "refuses a group name longer than a group's name may be" do
    file["group"]["name"] = "Z" * 251

    expect(pointers(file)).to contain_exactly("/group/name")
  end
end
