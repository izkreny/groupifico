# WHY: the check against `config/schemas/group_import.json` lives in the model rather than in `groups:check`, so the importer and the task refuse the same files for the same reasons.
class Group::ImportFile
  SCHEMA = Rails.root.join("config/schemas/group_import.json")

  Error = Data.define(:pointer, :message)

  attr_reader :errors

  def initialize(json)
    @errors = check(json)
  end

  def valid? = errors.empty?

  private
    def check(json)
      JSONSchemer.schema(SCHEMA).validate(JSON.parse(json)).map { Error.new(pointer: it["data_pointer"], message: it["error"]) }
    rescue JSON::ParserError => error
      [ Error.new(pointer: nil, message: error.message) ]
    end
end
