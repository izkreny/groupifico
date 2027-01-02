require "rails_helper"

RSpec.describe Group::ImportFile do
  # WHY: a let, because every example starts from the same smallest valid file and changes one thing in it.
  let(:file) { JSON.parse(file_fixture("group_import.json").read) }

  def errors(data) = described_class.new(data.to_json).errors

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

    expect(errors(file)).to contain_exactly(a_string_including("`/format`"))
  end

  # WHY: GHI-571 AC5.
  it "accepts a member with nothing but an email and a status history" do
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "inactive", "starts_on" => "2020-02-11" } ] }

    expect(errors(file)).to be_empty
  end

  # WHY: GHI-571 AC6.
  it "refuses a status, answer, category or role the app does not know" do
    file["members"][0]["status_history"][0]["status"] = "invited"
    file["members"][0]["roles"] = [ "conductor" ]
    file["events"][0]["status"] = "postponed"
    file["events"][0]["category"] = "concert"
    file["events"][0]["registrations"][0]["answer"] = "attending"

    expect(errors(file)).to contain_exactly(
      a_string_including("`/members/0/status_history/0/status`"), a_string_including("`/members/0/roles/0`"), a_string_including("`/events/0/status`"),
      a_string_including("`/events/0/category`"), a_string_including("`/events/0/registrations/0/answer`")
    )
  end

  # WHY: GHI-727 AC3. The key's old name, so a file made before the rename is refused rather than imported without its answers.
  it "refuses a registration giving its answer under status" do
    registration = file["events"][0]["registrations"][0]
    registration["status"] = registration.delete("answer")

    expect(errors(file)).to contain_exactly(
      a_string_including("`/events/0/registrations/0/status`"), a_string_ending_with("missing required properties: answer")
    )
  end

  # WHY: GHI-729 AC9. The answers a file made before `unanswered` carries, refused rather than read as anything.
  it "refuses the retired answers reserved and response_requested" do
    registrations = file["events"][0]["registrations"]
    file["members"] << { "email" => "mia@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-02-11" } ] }
    registrations[0]["answer"] = "reserved"
    registrations << { "member" => "mia@example.com", "answer" => "response_requested" }

    expect(errors(file)).to contain_exactly(a_string_including("`/events/0/registrations/0/answer`"), a_string_including("`/events/0/registrations/1/answer`"))
  end

  # WHY: GHI-571 AC6. The app's own lists define what it knows, so a value the app adds and the schema lacks fails here.
  it "accepts every status, answer, category and role the app knows" do
    event = file["events"][0]
    file["members"][0]["roles"] = Role::NAMES
    file["events"] = Event.statuses.keys.map { event.merge("status" => it) } + Event.categories.keys.map { event.merge("category" => it) }
    file["events"][0]["registrations"] = Registration.answers.keys.map do |answer|
      file["members"] << { "email" => "#{answer}@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-02-11" } ] }
      { "member" => "#{answer}@example.com", "answer" => answer }
    end

    expect(errors(file)).to be_empty
  end

  # WHY: GHI-571 AC6. A file holds one group, so each group type the app knows gets a file of its own.
  it "accepts every group type the app knows" do
    files = Group.group_types.keys.map { file.merge("group" => file["group"].merge("group_type" => it)) }

    expect(files.map { errors(it) }).to all(be_empty)
  end

  # WHY: GHI-571 AC7.
  it "refuses an event time without its UTC offset" do
    file["events"][0]["starts_at"] = "2023-03-18T19:00:00"

    expect(errors(file)).to contain_exactly(a_string_including("`/events/0/starts_at`"))
  end

  # WHY: GHI-571 AC3.
  it "names every error with the JSON pointer of the value at fault" do
    file["members"][0]["email"] = "not-an-address"
    file["events"][0].delete("ends_at")

    expect(errors(file)).to contain_exactly(a_string_including("`/members/0/email`"), a_string_including("`/events/0`").and(a_string_including("ends_at")))
  end

  # WHY: GHI-571 AC4.
  it "refuses text that is not JSON with the parser's message, naming the line" do
    expect(described_class.new(%({\n  "format": 1,\n}\n)).errors).to contain_exactly(a_string_including("line 3"))
  end

  # WHY: GHI-571 AC4. JSON is UTF-8 text, and a file saved as Windows-1250 still parses.
  it "refuses text that is not UTF-8, naming the line" do
    text = file_fixture("group_import.json").read.b.sub("Horvat", "Babi\xE8".b).force_encoding(Encoding::UTF_8)

    expect(described_class.new(text).errors).to contain_exactly("the file is not UTF-8 text, at line 11")
  end

  # WHY: GHI-571 N1. Only a member's email is required, so a misspelt optional key must fail rather than be dropped.
  it "refuses a key the format does not name" do
    file["members"][0]["frist_name"] = "Ana"

    expect(errors(file)).to contain_exactly(a_string_including("`/members/0/frist_name`"))
  end

  # WHY: GHI-571 N4. The description's 25,000 is the model's, below its column's 100,000.
  it "refuses a group name or description longer than a group keeps" do
    file["group"].merge!("name" => "a" * 251, "description" => "a" * 25_001)

    expect(errors(file)).to contain_exactly(a_string_including("`/group/name`"), a_string_including("`/group/description`"))
  end

  # WHY: GHI-571 N4.
  it "refuses address fields longer than an address keeps" do
    file["addresses"][0].merge!(
      "name" => "a" * 251, "street_name" => "a" * 251, "building_number" => "a" * 251, "city" => "a" * 251,
      "postal_code" => "a" * 101, "state_code" => "a" * 51, "country_code" => "a" * 6
    )

    expect(errors(file)).to contain_exactly(
      a_string_including("`/addresses/0/name`"), a_string_including("`/addresses/0/street_name`"), a_string_including("`/addresses/0/building_number`"),
      a_string_including("`/addresses/0/city`"), a_string_including("`/addresses/0/postal_code`"), a_string_including("`/addresses/0/state_code`"),
      a_string_including("`/addresses/0/country_code`")
    )
  end

  # WHY: GHI-571 N4. The email is 252 characters, each of its domain labels short enough to stay a valid address.
  it "refuses member fields longer than a member's profile keeps" do
    file["members"] << { "email" => "aaaa@#{"b" * 60}.#{"b" * 60}.#{"b" * 60}.#{"b" * 60}.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-02-11" } ] }
    file["members"][0].merge!("first_name" => "a" * 251, "last_name" => "a" * 251, "mobile_phone" => "1" * 51)

    expect(errors(file)).to contain_exactly(
      a_string_including("`/members/0/first_name`"), a_string_including("`/members/0/last_name`"),
      a_string_including("`/members/0/mobile_phone`"), a_string_including("`/members/1/email`")
    )
  end

  # WHY: GHI-571 N4. The description's 25,000 is the model's, below its column's 100,000.
  it "refuses an event name or description longer than an event keeps" do
    file["events"][0].merge!("name" => "a" * 251, "description" => "a" * 25_001)

    expect(errors(file)).to contain_exactly(a_string_including("`/events/0/name`"), a_string_including("`/events/0/description`"))
  end

  # WHY: GHI-478 AC5.
  it "refuses a history date after today" do
    travel_to Date.new(2026, 6, 1)
    file["members"] << { "email" => "iva@example.com", "status_history" => [ { "status" => "active", "starts_on" => "2026-06-02" } ] }

    expect(errors(file)).to contain_exactly("value at `/members/1/status_history/0/starts_on` is after today")
  end

  # WHY: GHI-478 AC5.
  it "refuses two history rows of one member on one day" do
    file["members"][0]["status_history"] << { "status" => "inactive", "starts_on" => "2021-09-01" }

    expect(errors(file)).to contain_exactly("value at `/members/0/status_history/3/starts_on` is the same day as `/members/0/status_history/1/starts_on`")
  end

  # WHY: GHI-478 AC5. `User` stores an email stripped and downcased, so the two spellings are one account.
  it "refuses one email on two members, however it is cased" do
    file["members"] << { "email" => "Ana@Example.com", "status_history" => [ { "status" => "active", "starts_on" => "2020-02-11" } ] }

    expect(errors(file)).to contain_exactly("value at `/members/1/email` is the same email as `/members/0/email`")
  end

  # WHY: GHI-478 AC6. The owner's rows are listed out of date order, so the latest status is read by date, not by position.
  it "refuses a file whose only owner ends paused" do
    file["members"][0]["status_history"] = [
      { "status" => "paused", "starts_on" => "2022-03-01" }, { "status" => "active", "starts_on" => "2019-01-08" }
    ]

    expect(errors(file)).to contain_exactly("value at `/members` holds no member with the owner role whose latest status is active")
  end

  it "refuses a group address key that names no address in the file" do
    file["group"]["address"] = "church"

    expect(errors(file)).to contain_exactly("value at `/group/address` names no address in `/addresses`")
  end

  # WHY: GHI-572 AC1. A key names one address, so the group and the events naming it point at one place.
  it "refuses two addresses with one key" do
    file["addresses"] << { "key" => "hall", "name" => "Hall annex" }

    expect(errors(file)).to contain_exactly("value at `/addresses/1/key` is the same key as `/addresses/0/key`")
  end

  # WHY: GHI-572 AC5.
  it "refuses an event address key that names no address in the file" do
    file["events"][0]["address"] = "church"

    expect(errors(file)).to contain_exactly("value at `/events/0/address` names no address in `/addresses`")
  end

  # WHY: GHI-572 AC5.
  it "refuses an event creator, manager or registration naming no member of the file" do
    file["events"][0].merge!("creator" => "iva@example.com", "manager" => "eva@example.com")
    file["events"][0]["registrations"] << { "member" => "mia@example.com", "answer" => "no" }

    expect(errors(file)).to contain_exactly(
      "value at `/events/0/creator` names no member in `/members`",
      "value at `/events/0/manager` names no member in `/members`",
      "value at `/events/0/registrations/1/member` names no member in `/members`"
    )
  end

  # WHY: GHI-572 AC5. The end is written in another offset, so it is the start's moment though its text sorts after it.
  it "refuses an event that does not end after it starts" do
    file["events"][0]["ends_at"] = "2023-03-18T20:00:00+02:00"

    expect(errors(file)).to contain_exactly("value at `/events/0/ends_at` is not after `/events/0/starts_at`")
  end

  # WHY: GHI-572 AC5. RFC 3339 allows a space where the T goes, which the schema passes.
  it "refuses an event ending before it starts, its times written with a space" do
    file["events"][0].merge!("starts_at" => "2023-03-18 19:00:00+01:00", "ends_at" => "2023-03-18 18:00:00+01:00")

    expect(errors(file)).to contain_exactly("value at `/events/0/ends_at` is not after `/events/0/starts_at`")
  end

  # WHY: GHI-572 AC5. `User` stores an email stripped and downcased, so the two spellings are one member.
  it "refuses two registrations of one member on one event, however the email is cased" do
    file["events"][0]["registrations"] << { "member" => "Ana@Example.com", "answer" => "no" }

    expect(errors(file)).to contain_exactly("value at `/events/0/registrations/1/member` is the same member as `/events/0/registrations/0/member`")
  end

  describe "#history" do
    it "lists a member's changes by date, merging consecutive ones of one status into the earliest" do
      member = { "status_history" => [
        { "status" => "active", "starts_on" => "2021-09-01" }, { "status" => "paused", "starts_on" => "2020-05-04" },
        { "status" => "active", "starts_on" => "2019-01-08" }, { "status" => "active", "starts_on" => "2022-03-01" }
      ] }

      expect(described_class.new(file.to_json).history(member)).to eq [
        described_class::Change.new(status: "active", starts_on: Date.new(2019, 1, 8)),
        described_class::Change.new(status: "paused", starts_on: Date.new(2020, 5, 4)),
        described_class::Change.new(status: "active", starts_on: Date.new(2021, 9, 1))
      ]
    end
  end
end
