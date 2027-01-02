module AddressesHelper
  MAP_SEARCH_URL = "https://www.google.com/maps/search/"

  # Where the place is, in the one line frame 2f gives it - "Obala 14, 10000 Zagreb" - under the
  # name the screen states separately. The four fields that line names and no more: the coordinates
  # are machine values, and the country is on the form because a group can meet abroad rather than
  # because a reader of its own group's address needs telling which country it is in.
  #
  # `compact_blank` at both levels rather than one, because an address with a city and no street
  # would otherwise open on a comma and one with neither would be a bare comma.
  def address_summary(address)
    [ address_street(address), address_area(address) ].compact_blank.join(", ")
  end

  # Where the place is, in the one line the event's screen draws under its name. The country is the exception rather than the rule: a member needs it only for a place outside the country of the group's own address, so it takes that address to compare with.
  def address_short(address, home:)
    # WHY: compared trimmed and in capitals, because the country is free text and addresses already saved carry it as it was typed.
    country, home_country = [ address, home ].map { it&.country_code.to_s.strip.upcase }
    abroad = address.country_code if home_country.present? && home_country != country

    [ address_street(address), address.city, abroad ].compact_blank.join(", ")
  end

  def address_street(address)
    [ address.street_name, address.building_number ].compact_blank.join(" ")
  end

  def address_area(address)
    [ address.postal_code, address.city ].compact_blank.join(" ")
  end

  # Every address in the app is a link that opens the reader's map application. A maps URL rather
  # than the `geo:` URI the wireframes name for mobile: both mobile platforms hand this host to
  # their own maps app, where no desktop browser has a handler for `geo:` at all. Coordinates win
  # where the record carries them, because a search on them lands on the place rather than near it.
  def address_map_url(address)
    query = if address.latitude && address.longitude
      "#{address.latitude},#{address.longitude}"
    else
      [ address.name, address.street_name, address.building_number, address.city, address.country_code ].compact_blank.join(", ")
    end

    "#{MAP_SEARCH_URL}?#{{ api: 1, query: }.to_query}"
  end
end
