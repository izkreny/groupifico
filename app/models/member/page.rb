# WHY: the members list's Inactive tab paged by the stored sort key then `id`, per ADR 0009, so a member who leaves or joins the tab shifts nothing after the cursor.
class Member::Page < Page
  # WHY: the key written as hex, since it is binary and a URL carries text, then the `id`; an odd count of digits or anything else is no cursor, and the tab starts at the top.
  CURSOR = /\A((?:\h\h)+)_(\d+)\z/

  private
    def column = "members.sort_key"

    # WHY: bound as binary, which the SQLite adapter quotes as a BLOB literal. A plain string binds as TEXT, which SQLite orders below every BLOB, so every member would follow the cursor and the next page would repeat the first.
    def read_cursor(after)
      key, id = CURSOR.match(after)&.captures
      [ ActiveModel::Type::Binary::Data.new([ key ].pack("H*")), id.to_i ] if key
    end

    def write_cursor(member) = member.sort_key.unpack1("H*")
end
