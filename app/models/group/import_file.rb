# WHY: the check against `config/schemas/group_import.json` lives in the model rather than in `groups:check`, so the importer and the task refuse the same files for the same reasons.
class Group::ImportFile
  SCHEMA = Rails.root.join("config/schemas/group_import.json")

  attr_reader :errors

  def initialize(json)
    @errors = check(json)
  end

  def valid? = errors.empty?

  private
    # WHY: the encoding is checked before parsing, because `JSON.parse` takes bytes no UTF-8 text holds into a name, so a file saved as Windows-1250 would otherwise pass.
    def check(json)
      if line = first_line_not_in_utf8(json)
        [ "the file is not UTF-8 text, at line #{line}" ]
      else
        JSONSchemer.schema(SCHEMA).validate(JSON.parse(json)).map { it["error"] }
      end
    rescue JSON::ParserError => error
      [ error.message ]
    end

    def first_line_not_in_utf8(json)
      json.each_line.with_index(1).find { |text, _| !text.valid_encoding? }&.last
    end
end
