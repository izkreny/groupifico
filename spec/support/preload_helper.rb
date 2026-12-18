# The preloads a block sends, each as `table.key=ids` with its bound ids sorted and every repeat kept, told apart from its other queries by the shape `includes` gives one: every column of one table, filtered on one key, with no order and no limit.
module PreloadHelper
  PRELOAD = /\ASELECT "(\w+)"\.\* FROM "\1" WHERE "\1"\."(\w+)" (?:= \?|IN \([?, ]+\))\z/

  def preloads_sent
    preloads = []
    record = ->(*, payload) do
      next unless (table, key = payload[:sql].match(PRELOAD)&.captures)

      binds = payload[:type_casted_binds]
      preloads << "#{table}.#{key}=#{(binds.respond_to?(:call) ? binds.call : binds).sort.join(",")}"
    end
    ActiveSupport::Notifications.subscribed(record, "sql.active_record") { yield }
    preloads
  end
end

RSpec.configure do |config|
  config.include PreloadHelper, type: :request
end
