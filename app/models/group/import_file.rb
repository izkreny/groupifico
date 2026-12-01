# WHY: the check against `config/schemas/group_import.json` lives in the model rather than in `groups:check`, so the importer and the task refuse the same files for the same reasons. The same holds for the rules a schema cannot state, which are checked here once the schema passes.
class Group::ImportFile
  SCHEMA = Rails.root.join("config/schemas/group_import.json")

  # One change of a member's history as the file gives it: from `starts_on` on, the member's status is `status`.
  Change = Data.define(:status, :starts_on)

  attr_reader :data, :errors

  def initialize(json)
    @errors = check(json)
  end

  def valid? = errors.empty?

  # A member's history in date order, consecutive changes to one status merged into the earliest, since a file may list them in any order and repeat a status a spreadsheet wrote down twice.
  def history(member)
    member["status_history"]
      .map { Change.new(status: it["status"], starts_on: Date.iso8601(it["starts_on"])) }
      .sort_by(&:starts_on)
      .chunk_while { |earlier, later| earlier.status == later.status }
      .map(&:first)
  end

  # The member recorded as making every imported change: the first in the file who holds `owner` and ends active, since an import has no acting member.
  def updater
    data["members"].find { it.fetch("roles", []).include?(Role::OWNER) && history(it).last.status == "active" }
  end

  private
    # WHY: the encoding is checked before parsing, because `JSON.parse` takes bytes no UTF-8 text holds into a name, so a file saved as Windows-1250 would otherwise pass.
    def check(json)
      if line = first_line_not_in_utf8(json)
        [ "the file is not UTF-8 text, at line #{line}" ]
      else
        @data = JSON.parse(json)
        JSONSchemer.schema(SCHEMA).validate(data).map { it["error"] }.presence || refusals_beyond_the_schema
      end
    rescue JSON::ParserError => error
      [ error.message ]
    end

    def first_line_not_in_utf8(json)
      json.each_line.with_index(1).find { |text, _| !text.valid_encoding? }&.last
    end

    def refusals_beyond_the_schema
      [ *repeated_address_keys, *unknown_group_address, *history_dates_refused, *repeated_emails, *no_active_owner, *events_refused ]
    end

    def repeated_address_keys
      repeats(data["addresses"].each_with_index.map { |address, index| [ "/addresses/#{index}/key", address["key"] ] }, "key")
    end

    def unknown_group_address
      key = data["group"]["address"]
      "value at `/group/address` names no address in `/addresses`" if key && data["addresses"].none? { it["key"] == key }
    end

    def history_dates_refused
      data["members"].each_with_index.flat_map do |member, index|
        days = {}

        member["status_history"].each_with_index.filter_map do |change, position|
          pointer   = "/members/#{index}/status_history/#{position}/starts_on"
          starts_on = Date.iso8601(change["starts_on"])

          if starts_on.future?
            "value at `#{pointer}` is after today"
          elsif (same_day = days[starts_on])
            "value at `#{pointer}` is the same day as `#{same_day}`"
          else
            days[starts_on] = pointer
            nil
          end
        end
      end
    end

    # WHY: compared as `User` stores an email, so two spellings of one address are caught here rather than as a refused member halfway through the import.
    def repeated_emails
      repeats(data["members"].each_with_index.map { |member, index| [ "/members/#{index}/email", email_key(member["email"]) ] }, "email")
    end

    # WHY: a same-day pair leaves the latest status undecided, so the owner check waits until the dates pass.
    def no_active_owner
      "value at `/members` holds no member with the owner role whose latest status is active" if history_dates_refused.empty? && updater.nil?
    end

    def events_refused
      data["events"].each_with_index.flat_map do |event, index|
        pointer = "/events/#{index}"

        [ *unknown_event_address(event, pointer), *unknown_event_members(event, pointer), *ends_not_after_start(event, pointer), *repeated_registrations(event, pointer) ]
      end
    end

    def unknown_event_address(event, pointer)
      "value at `#{pointer}/address` names no address in `/addresses`" if event["address"] && data["addresses"].none? { it["key"] == event["address"] }
    end

    # WHY: any member of the file will do, an inactive one included, since a member who has left still created, ran or answered the events of their time.
    def unknown_event_members(event, pointer)
      emails = { "#{pointer}/creator" => event["creator"], "#{pointer}/manager" => event["manager"] }
      registrations(event).each_with_index { |registration, position| emails["#{pointer}/registrations/#{position}/member"] = registration["member"] }

      emails.compact.filter_map { |at, email| "value at `#{at}` names no member in `/members`" unless member_emails.include?(email_key(email)) }
    end

    # WHY: compared as moments rather than as text, since two offsets can write one moment differently, and by the rule `Event` holds an event to, so an event the importer would refuse is refused here with its pointer. Read with `Time.zone.parse`, which takes every form of RFC 3339 the schema passes, a space for the T included, as Active Record does when the importer stores them.
    def ends_not_after_start(event, pointer)
      "value at `#{pointer}/ends_at` is not after `#{pointer}/starts_at`" unless Time.zone.parse(event["ends_at"]) > Time.zone.parse(event["starts_at"])
    end

    def repeated_registrations(event, pointer)
      repeats(registrations(event).each_with_index.map { |registration, position| [ "#{pointer}/registrations/#{position}/member", email_key(registration["member"]) ] }, "member")
    end

    def registrations(event) = event.fetch("registrations", [])

    def member_emails
      @member_emails ||= data["members"].to_set { email_key(it["email"]) }
    end

    def email_key(email) = User.normalize_value_for(:email, email)

    # Each value whose key an earlier value already holds, refused with the pointer of the first to hold it.
    def repeats(pointers_and_keys, noun)
      seen = {}

      pointers_and_keys.filter_map do |pointer, key|
        if seen[key]
          "value at `#{pointer}` is the same #{noun} as `#{seen[key]}`"
        else
          seen[key] = pointer
          nil
        end
      end
    end
end
