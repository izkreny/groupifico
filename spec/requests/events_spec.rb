require 'rails_helper'

RSpec.describe "Events", type: :request do
  describe "GET /groups/:group_id/events" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get group_events_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end

      # WHY: #430's destination is the whole page, so a member bounced from the past list returns to it rather than to the upcoming one.
      it "keeps the query string in the destination it carries to the sign-in page" do
        group = create(:group)

        get group_events_path(group, scope: "past")

        expect(response).to redirect_to new_session_path(return_to: "/groups/#{group.id}/events?scope=past")
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get group_events_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an active member" do
      # WHY: #368; a row trims its event's name and place, which the event's screen draws whole, so each carries its whole value in the `title`.
      # WHY: GHI-566 AC1. The place is plain text, so the name's link is the one titled link and the place's title rides on its span.
      it "carries a row's whole event and place name in each one's title" do
        member = create(:member, :active)
        event = create(:event, group: member.group, name: "The Extraordinarily Long Named Spring Concert", address: create(:address, name: "The Extraordinarily Long Named Community Hall"), starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 [title]").map { [ it.name, it["title"] ] }).to eq [ [ "a", "The Extraordinarily Long Named Spring Concert" ], [ "span", "The Extraordinarily Long Named Community Hall" ] ]
      end

      it "shows the events page" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response).to have_http_status :ok
      end

      # WHY: #508 AC4. The whole row opens the event's screen through its name's stretched link, so it still carries that one link and nothing new for a screen reader or the Tab order to meet.
      it "links each row to its event's screen once, by the name" do
        member = create(:member, :active)
        event  = create(:event, group: member.group, name: "Spring concert", status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_events_path(member.group)

        links = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(event)} a[href='#{group_event_path(member.group, event)}']")
        expect(links.map(&:text)).to eq [ "Spring concert" ]
      end

      # WHY: GHI-539 AC2. The archive box is the only thing that changes on a concluded row, so its icon keeps the status as its name and the muted icon ink.
      it "draws a concluded row's status as an archive box named concluded, in the muted icon ink" do
        member = create(:member, :active)
        event  = create(:event, :from_the_past, group: member.group)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        status = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(event)} > svg:first-child")
        expect([ status.at_css("path")["d"], status["aria-label"], status["class"].split.include?("text-icon-muted") ]).to eq [ path_of("solid", "archive-box"), "concluded", true ]
      end

      # WHY: #460 AC1. The screen's title names it, the list is a tab under it, and the funnel beside the + carries no text, so its accessible name is the only label it has.
      it "titles the screen Events, with an icon-only funnel named Filter events, the lists as tabs and no list menu" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        funnel = page.at_css("button[aria-label='Filter events']")
        tabs = page.css("nav[aria-label='Event lists'] a")
        expect([ page.at_css("main h2")&.text, funnel.text.strip, funnel.at_css("svg").present?, page.at_css("details#scope").present? ]).to eq [ "Events", "", true, false ]
        expect([ tabs.map(&:text), tabs.map { it["aria-current"] } ]).to eq [ [ "Upcoming (0)", "Past (0)", "To do (0)", "Canceled (0)" ], [ "page", nil, nil, nil ] ]
      end

      # WHY: #460 AC2. One sheet, headed and closable like the join link's, holds every filter, and the list stays on its tab.
      it "offers the filter sheet's groups and buttons" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#event_filter_dialog")
        expect([ sheet.at_css("h2").text, sheet.at_css("form[method=dialog] button[aria-label=Close]").present? ]).to eq [ "Filter events", true ]
        expect(sheet.css("fieldset").map { [ it.at_css("legend").text, it.css("input").map { |input| input["aria-label"] } ] }).to eq [
          [ "Category", %w[ Gig Rehearsal Other ] ], [ "My answer", [ "Yes", "Maybe", "No", "Unanswered" ] ]
        ]
        expect(sheet.css("button.btn").map { it.text.squish }.last(2)).to eq [ "Clear all", "Show 0 events" ]
      end

      # WHY: the sheet carries the open tab, so its count and its applied picks stay on that list; the upcoming list is the URL with no `scope`.
      it "carries the open tab in the sheet's form" do
        member = create(:member, :active)
        sign_in_as(member.user)
        get group_events_path(member.group)
        upcoming = Nokogiri::HTML(response.body).at_css("dialog form input[type=hidden][name=scope]")

        get group_events_path(member.group, scope: "past")

        past = Nokogiri::HTML(response.body).at_css("dialog form input[type=hidden][name=scope]")
        expect([ upcoming, past&.[]("value") ]).to eq [ nil, "past" ]
      end

      # WHY: #460 AC3 and #495 AC2. "Managed by me" narrows nothing for someone who manages none of the group's events and "Created by me" nothing for someone who created none, so a manager who created none is offered the first alone, and the group is not drawn while it holds neither.
      it "offers Managed by me alone to a member who manages one of the group's events and created none" do
        member = create(:member, :active)
        sign_in_as(member.user)
        get group_events_path(member.group)
        neither = miscellaneous_picks(response.body)
        confirmed_event(create(:member, :active, group: member.group), days: 3).update!(manager: member)

        get group_events_path(member.group)

        expect([ neither, miscellaneous_picks(response.body) ]).to eq [ nil, [ "Managed by me" ] ]
      end

      # WHY: #495 AC1. Someone who created one of the group's events is offered "Created by me", alone or ahead of "Managed by me", as the owner settled on PR #636.
      it "offers Created by me to a member who created one of the group's events, ahead of Managed by me where that is offered too" do
        member = create(:member, :active)
        sign_in_as(member.user)
        confirmed_event(member, days: 3)
        get group_events_path(member.group)
        created_only = miscellaneous_picks(response.body)
        confirmed_event(create(:member, :active, group: member.group), days: 4).update!(manager: member)

        get group_events_path(member.group)

        expect([ created_only, miscellaneous_picks(response.body) ]).to eq [ [ "Created by me" ], [ "Created by me", "Managed by me" ] ]
      end

      # WHY: #460 AC5 and AC6. Each filter's chip is one link, its label included, to the list with everything else still on, and "Clear all" drops every filter but keeps the tab, since the tab is not a filter.
      it "shows each filter as a removable chip, then Clear all keeping the tab" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past", category: %w[ gig ], answer: %w[ yes ])

        page = Nokogiri::HTML(response.body)
        expect(page.css("a[aria-label^='Remove ']").map { [ it["aria-label"], it.text.squish, it[:href] ] }).to eq [
          [ "Remove Gig", "Gig", group_events_path(member.group, scope: "past", answer: %w[ yes ]) ],
          [ "Remove Yes", "Yes", group_events_path(member.group, scope: "past", category: %w[ gig ]) ]
        ]
        expect(page.at_xpath("//a[normalize-space()='Clear all']")&.[](:href)).to eq group_events_path(member.group, scope: "past")
      end

      # WHY: #495 AC3 and AC4. The URL is the only place a filter lives, so carrying the created filter narrows the rows and the tab's count to the member's own events and draws its chip.
      it "narrows the list, its count and its chips to the events the member created when the URL carries the created filter" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert")
        confirmed_event(create(:member, :active, group: member.group), days: 4, name: "Christmas concert")
        sign_in_as(member.user)

        get group_events_path(member.group, created: "1")

        page = Nokogiri::HTML(response.body)
        expect([ page.css("a[aria-label^='Remove ']").map { [ it["aria-label"], it[:href] ] }, page.at_css("nav[aria-label='Event lists'] a").text, page.text.include?("Advent concert"), page.text.include?("Christmas concert") ]).to eq [ [ [ "Remove Created by me", group_events_path(member.group) ] ], "Upcoming (1)", true, false ]
      end

      # WHY: #495 AC2. A member who created none of the group's events is not offered the created filter, so a URL carrying it lists the events as though it were absent.
      it "ignores the created filter in the URL for a member who created none of the group's events" do
        member = create(:member, :active)
        confirmed_event(create(:member, :active, group: member.group), days: 4, name: "Christmas concert")
        sign_in_as(member.user)

        get group_events_path(member.group, created: "1")

        page = Nokogiri::HTML(response.body)
        expect([ page.at_css("a[aria-label^='Remove ']"), page.text.include?("Christmas concert") ]).to eq [ nil, true ]
      end

      # WHY: #460 AC5. With no filter on there is nothing to remove, so no chip row is drawn.
      it "draws no chip row while no filter is on" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(Nokogiri::HTML(response.body).at_xpath("//a[normalize-space()='Clear all']")).to be_nil
      end

      # WHY: #484 AC12 and AC13. Each tab counts what it would list with every filter on, zero included, and its name says what the count counts, so the tab reads "Upcoming (1)" and is named "Upcoming (1 event)".
      it "names each tab with how many events it would list under the filters on" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert", category: :gig)
        confirmed_event(member, days: 4, name: "Section rehearsal", category: :rehearsal)
        confirmed_event(member, days: -2, name: "Summer gig", category: :gig)
        sign_in_as(member.user)

        get group_events_path(member.group, category: %w[ gig ])

        tabs = Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a")
        expect(tabs.map { [ it.text, it["aria-label"] ] }).to eq [ [ "Upcoming (1)", "Upcoming (1 event)" ], [ "Past (1)", "Past (1 event)" ], [ "To do (0)", "To do (0 events)" ], [ "Canceled (0)", "Canceled (0 events)" ] ]
      end

      # WHY: #484 AC14. Every count stops at 99+, so a hundred events read as 99+ on the tab, in its name and on the sheet's button, the noun staying plural.
      it "caps the tab's count and the sheet's at 99+" do
        member = create(:member, :active)
        create_list(:event, 100, :from_the_future, group: member.group, creator: member, status: :confirmed)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        upcoming = page.at_css("nav[aria-label='Event lists'] a[aria-current=page]")
        expect([ upcoming.text, upcoming["aria-label"], page.at_css("dialog#event_filter_dialog button.btn-primary").text.squish ]).to eq [ "Upcoming (99+)", "Upcoming (99+ events)", "Show 99+ events" ]
      end

      # WHY: #460 AC9. Each tab is a link carrying every filter on, so switching lists keeps them, and opened from Past so Upcoming's link is seen to drop the open list.
      it "links each tab to its list with every filter still on" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past", category: %w[ gig ], answer: %w[ yes ])

        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a").map { it[:href] }).to eq [
          group_events_path(member.group, category: %w[ gig ], answer: %w[ yes ]),
          group_events_path(member.group, scope: "past", category: %w[ gig ], answer: %w[ yes ]),
          group_events_path(member.group, scope: "to_do", category: %w[ gig ], answer: %w[ yes ]),
          group_events_path(member.group, scope: "canceled", category: %w[ gig ], answer: %w[ yes ])
        ]
      end

      # WHY: #458 AC1 and AC2. Who may create an event is `EventPolicy#create?`, and the + carries no text of its own, so its accessible name is the only label it has.
      it "offers a member who may create events an icon-only + named New event, linking the new event form" do
        owner = create(:member, :owner)
        sign_in_as(owner.user)

        get group_events_path(owner.group)

        link = Nokogiri::HTML(response.body).at_css("a[href='#{new_group_event_path(owner.group)}']")
        expect([ link["aria-label"], link.text.strip, link.css("svg").size ]).to eq [ "New event", "", 1 ]
      end

      # WHY: #458 AC3. A refused member gets no control rather than a disabled one, so the assertion is the route's absence, not a class.
      it "offers a plain member no +" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).not_to include %(href="#{new_group_event_path(member.group)}")
      end

      # `:from_the_future` rather than the bare factory, whose `starts_at` is a random point in a
      # year either side of today: this list shows the upcoming events, so half of those rolls put
      # the event this example is looking for on the other list.
      it "lists only events from groups the acting user belongs to" do
        member = create(:member, :active)
        own_event = create(:event, :from_the_future, group: member.group, creator: member)
        other_event = create(:event, :from_the_future)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include %(id="#{ActionView::RecordIdentifier.dom_id(own_event)}")
        expect(response.body).not_to include %(id="#{ActionView::RecordIdentifier.dom_id(other_event)}")
      end
    end

    context "when the open tab holds more than one page" do
      # WHY: GHI-608 AC1. A tab opens on its first 10 events, in its order, with "Load more" below them while more follow.
      it "lists the first 10 events with Load more below them when an eleventh follows" do
        member = create(:member, :active)
        upcoming_days(member, 1..11)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        expect([ row_names(page), page.css("turbo-frame#events_next_page a").map { it.text.squish } ]).to eq [ (1..10).map { "Day #{it}" }, [ "Load more" ] ]
      end

      # WHY: GHI-608 AC1. With nothing after the last event shown there is no button.
      it "draws no Load more when the tab holds exactly 10 events" do
        member = create(:member, :active)
        upcoming_days(member, 1..10)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        expect([ row_names(page).size, page.css("turbo-frame#events_next_page a").size ]).to eq [ 10, 0 ]
      end

      # WHY: GHI-608 AC5. A full request for the URL a "Load more" left draws every event through its cursor and the 10 after it, so reload and Back show the rows the reader had loaded, and the next link carries on from the last of them.
      it "lists every event through the cursor and the 10 after it, Load more carrying on from the last" do
        member = create(:member, :active)
        days = upcoming_days(member, 1..25)
        sign_in_as(member.user)

        get group_events_path(member.group, after: "2030-01-10 18:00:00_#{days[9].id}")

        page = Nokogiri::HTML(response.body)
        expect([ row_names(page), cursor_of(page.at_css("turbo-frame#events_next_page a")) ]).to eq [ (1..20).map { "Day #{it}" }, "2030-01-20 18:00:00_#{days[19].id}" ]
      end

      # WHY: GHI-608 AC5. A tab, a chip and Clear all each start their list again at the top, so none carries the cursor the URL holds, and neither does the sheet's form.
      it "leaves the cursor off every tab, chip and Clear all link and out of the sheet's form" do
        member = create(:member, :active)
        days = upcoming_days(member, 1..11)
        sign_in_as(member.user)

        get group_events_path(member.group, category: %w[ other ], after: "2030-01-10 18:00:00_#{days[9].id}")

        page = Nokogiri::HTML(response.body)
        links = page.css("nav[aria-label='Event lists'] a, a[aria-label^='Remove ']") + page.xpath("//a[normalize-space()='Clear all']")
        expect([ links.size, links.map { it[:href] }.grep(/after/), page.css("#event_filter_dialog [name=after]").size ]).to eq [ 6, [], 0 ]
      end

      # WHY: GHI-608 AC2 and AC7. The frame "Load more" loads into gets the 10 events after the cursor as a stream appending them to the list, the status line saying what loaded, and the next link, and nothing of the page around them.
      it "answers the next page's frame with the events after the cursor, appended to the list, and the next link" do
        member = create(:member, :active)
        days = upcoming_days(member, 1..25)
        sign_in_as(member.user)

        get group_events_path(member.group, after: "2030-01-10 18:00:00_#{days[9].id}"), headers: { "Turbo-Frame" => "events_next_page" }

        frame = Nokogiri::HTML(response.body).at_css("turbo-frame#events_next_page")
        appended = frame.at_css("turbo-stream[action=append][target=events_list] template")
        expect([ row_names(appended), frame.at_css("turbo-stream[action=update][target=events_status] template").text.squish, cursor_of(frame.at_xpath("./a")), response.body.include?("Event lists") ]).to eq [ (11..20).map { "Day #{it}" }, "10 more events loaded", "2030-01-20 18:00:00_#{days[19].id}", false ]
      end

      # WHY: GHI-608 AC6. The filter sheet's count is a frame on the same URL, so its request still gets the whole list, its count among it.
      it "answers the filter sheet's count frame with the whole list" do
        member = create(:member, :active)
        upcoming_days(member, 1..11)
        sign_in_as(member.user)

        get group_events_path(member.group), headers: { "Turbo-Frame" => "event_filter_count" }

        expect(Nokogiri::HTML(response.body).at_css("turbo-frame#event_filter_count button")&.text&.squish).to eq "Show 11 events"
      end

      # WHY: GHI-608 AC6. The tab's label and the sheet's "Show N events" count the tab's whole list, never the 10 rows loaded.
      it "counts the whole tab on its label and on the sheet's button" do
        member = create(:member, :active)
        upcoming_days(member, 1..25)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        expect([ page.at_css("nav[aria-label='Event lists'] a[aria-current=page]").text, page.at_css("dialog#event_filter_dialog button.btn-primary").text.squish ]).to eq [ "Upcoming (25)", "Show 25 events" ]
      end

      # WHY: GHI-608 AC7. The button's name is its visible text, it replaces the history entry, its frame never loads by itself, and the status region sits in the first markup outside every frame.
      it "draws Load more named by its text, replacing the history entry, beside a status region outside its frame" do
        member = create(:member, :active)
        upcoming_days(member, 1..11)
        sign_in_as(member.user)

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        frame = page.at_css("turbo-frame#events_next_page")
        link = frame.at_css("a")
        status = page.at_css("#events_status")
        expect([ link["aria-label"], link["data-turbo-action"], frame["loading"], frame["src"] ]).to eq [ nil, "replace", nil, nil ]
        expect([ status["role"], status["aria-live"], status["aria-atomic"], status.ancestors("turbo-frame").size ]).to eq [ "status", "polite", "true", 0 ]
      end
    end

    # The create row of the events table marks `owner`, `administrator` and `events_administrator`,
    # and leaves `members_administrator` and `manager` blank; the owner and the plain member are
    # proven above.
    context "when signed in as an administrator" do
      it "offers the New button" do
        actor = create(:member, :active, :administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(response.body).to include %(href="#{new_group_event_path(actor.group)}")
      end

      # WHY: #462 AC2 and AC3.
      it "offers To do third and opens on Upcoming" do
        actor = create(:member, :active, :administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        tabs = Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a")
        expect([ tabs.map(&:text), tabs.map { it["aria-current"] } ]).to eq [ [ "Upcoming (0)", "Past (0)", "To do (0)", "Canceled (0)" ], [ "page", nil, nil, nil ] ]
      end
    end

    context "when signed in as an events administrator" do
      # Frame 4h's pencil, on every row.
      it "offers an Edit button on each row" do
        actor = create(:member, :active, :events_administrator)
        sooner = confirmed_event(actor, name: "Tuesday rehearsal", days: 2)
        later = confirmed_event(actor, name: "Sunday service", days: 5)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("##{ActionView::RecordIdentifier.dom_id(sooner)} a[href='#{edit_group_event_path(actor.group, sooner)}'][aria-label='Edit Tuesday rehearsal']")).to be_present
        expect(html.at_css("##{ActionView::RecordIdentifier.dom_id(later)} a[href='#{edit_group_event_path(actor.group, later)}'][aria-label='Edit Sunday service']")).to be_present
      end

      it "offers the New button" do
        actor = create(:member, :active, :events_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(response.body).to include %(href="#{new_group_event_path(actor.group)}")
      end

      it "offers no New button while the member is paused" do
        actor = create(:member, :paused, :events_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(response.body).not_to include %(href="#{new_group_event_path(actor.group)}")
      end

      # WHY: #462 AC2 and AC3. To do is the third tab, after Past, and Upcoming the one a bare URL opens on.
      it "offers To do third and opens on Upcoming" do
        actor = create(:member, :active, :events_administrator)
        confirmed_event(actor, days: -2, name: "Summer gig")
        confirmed_event(actor, days: 3, name: "Advent concert")
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        tabs = Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a")
        expect([ tabs.map(&:text), tabs.map { it["aria-current"] } ]).to eq [ [ "Upcoming (1)", "Past (1)", "To do (1)", "Canceled (0)" ], [ "page", nil, nil, nil ] ]
      end

      # WHY: #462 AC1. To do lists the event that ended while still confirmed and leaves out the confirmed one still ahead.
      it "lists on To do an event that ended without being concluded" do
        actor = create(:member, :active, :events_administrator)
        confirmed_event(actor, days: -2, name: "Summer gig")
        confirmed_event(actor, days: 3, name: "Advent concert")
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect([ response.body.include?("Summer gig"), response.body.include?("Advent concert") ]).to eq [ true, false ]
      end

      # WHY: #462 AC6. Every tab carries the filters on, Upcoming's link being the bare URL and To do's naming its own list.
      it "links each tab to its list with every filter still on, To do third" do
        actor = create(:member, :active, :events_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "past", category: %w[ gig ])

        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a").map { it[:href] }).to eq [
          group_events_path(actor.group, category: %w[ gig ]),
          group_events_path(actor.group, scope: "past", category: %w[ gig ]),
          group_events_path(actor.group, scope: "to_do", category: %w[ gig ]),
          group_events_path(actor.group, scope: "canceled", category: %w[ gig ])
        ]
      end

      # WHY: a To do list with nothing on it says so in its own words, since "Nothing coming up." would speak of the wrong list.
      it "says there is nothing to do when no event waits" do
        actor = create(:member, :active, :events_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(response.body).to include "Nothing to do."
      end

      # WHY: GHI-502 Q2 on #526. Confirming or concluding an event is an edit a paused member is refused, so the event waiting on whoever runs the events is not on their To do.
      it "says there is nothing to do while the member is paused" do
        actor = create(:member, :paused, :events_administrator)
        confirmed_event(actor, days: -2, name: "Summer gig")
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect([ Nokogiri::HTML(response.body).at_css("nav[aria-label='Event lists'] a[aria-current=page]")&.text, response.body.include?("Nothing to do.") ]).to eq [ "To do (0)", true ]
      end
    end

    # WHY: #462 AC2 and AC3. The other two columns that may edit the group's events, the events administrator being proven above.
    context "when signed in as an owner" do
      it "offers To do third and opens on Upcoming" do
        actor = create(:member, :active, :owner)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        tabs = Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a")
        expect([ tabs.map(&:text), tabs.map { it["aria-current"] } ]).to eq [ [ "Upcoming (0)", "Past (0)", "To do (0)", "Canceled (0)" ], [ "page", nil, nil, nil ] ]
      end
    end

    context "when signed in as a members administrator" do
      it "offers no New button" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(response.body).not_to include %(href="#{new_group_event_path(actor.group)}")
      end

      # WHY: GHI-502 AC1. Every column gets To do, third, after Past.
      it "offers To do third and opens on Upcoming" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        tabs = Nokogiri::HTML(response.body).css("nav[aria-label='Event lists'] a")
        expect([ tabs.map(&:text), tabs.map { it["aria-current"] } ]).to eq [ [ "Upcoming (0)", "Past (0)", "To do (0)", "Canceled (0)" ], [ "page", nil, nil, nil ] ]
      end
    end

    # Managing one event is a grant on that event alone, never on making new ones.
    context "when signed in as the manager of an event" do
      # A per-event grant, so the pencil shows on their event and on no other.
      it "offers an Edit button on the event they manage alone" do
        actor = create(:member, :active)
        create(:event, group: actor.group, manager: actor, name: "Ours", starts_at: 2.days.from_now)
        create(:event, group: actor.group, name: "Theirs", starts_at: 5.days.from_now)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("a[aria-label^='Edit ']").map { it["aria-label"] }).to eq [ "Edit Ours" ]
      end

      it "offers no New button" do
        actor = create(:member, :active)
        create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        expect(response.body).not_to include %(href="#{new_group_event_path(actor.group)}")
      end

      # WHY: GHI-529 AC1, AC2 and AC3. A manager runs their own event, so To do lists the ones they manage that wait on whoever runs them, oldest first, its tab counting those rows, and none somebody else manages or nobody does.
      it "lists on To do the waiting events they manage, and none somebody else manages or nobody does" do
        actor = create(:member, :active)
        ended = create(:event, :from_the_past, group: actor.group, creator: actor, manager: actor, name: "Harvest gig", status: :confirmed)
        ahead = create(:event, :from_the_future, group: actor.group, creator: actor, manager: actor, name: "Winter gala", status: :unconfirmed)
        create(:event, :from_the_future, group: actor.group, creator: actor, manager: create(:member, :active, group: actor.group), name: "Advent concert", status: :unconfirmed)
        create(:event, :from_the_past, group: actor.group, creator: actor, name: "Autumn fair", status: :confirmed)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("nav[aria-label='Event lists'] a[aria-current=page]").text).to eq "To do (2)"
        expect(html.css("#events li[id]").map { it["id"] }).to eq [ ended, ahead ].map { ActionView::RecordIdentifier.dom_id(it) }
      end

      # WHY: GHI-529 AC4. Confirming or concluding their event is an edit a paused manager is refused, so the event they manage is not on their To do.
      it "says there is nothing to do while the manager is paused" do
        actor = create(:member, :paused)
        create(:event, :from_the_future, group: actor.group, creator: actor, manager: actor, status: :unconfirmed)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect([ Nokogiri::HTML(response.body).at_css("nav[aria-label='Event lists'] a[aria-current=page]")&.text, response.body.include?("Nothing to do.") ]).to eq [ "To do (0)", true ]
      end
    end

    context "when the group has a next event" do
      # WHY: #457 AC1 and AC2. The soonest confirmed event sits between an unconfirmed event before it and a later one, so its row standing second is what proves the list draws it as an ordinary row in date order rather than lifting it out into a card.
      it "draws the group's next event as a row, in date order" do
        member = create(:member, :active)
        earlier = create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
        featured = confirmed_event(member, days: 2)
        later = confirmed_event(member, days: 5)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(Nokogiri::HTML(response.body).css("#events li[id]").map { it["id"] }).to eq [ earlier, featured, later ].map { ActionView::RecordIdentifier.dom_id(it) }
      end

      it "offers a plain member no Edit button" do
        member = create(:member, :active)
        confirmed_event(member, days: 2)
        confirmed_event(member, days: 5)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(Nokogiri::HTML(response.body).css("a[aria-label^='Edit ']")).to be_empty
      end

      # Where the question stands, which is the one thing about it this screen decides: under each row whose reader owes an answer, inside the list's wrapper, `id="events"`. The count is what makes "each" mean anything, since either copy alone satisfies the match.
      # WHY: GHI-729 AC3. One of the two was sent a request, and both are asked.
      it "puts the question under every unanswered row, whether or not a request was sent" do
        owner = create(:member, :owner)
        sooner = confirmed_event(owner, days: 2, name: "Tuesday rehearsal")
        later = confirmed_event(owner, days: 5, name: "Sunday service")
        create(:registration, event: sooner, member: owner, answer: :unanswered)
        create(:registration, event: later, member: owner, answer: :unanswered, answer_requested_at: 1.day.ago)
        sign_in_as(owner.user)

        get group_events_path(owner.group)

        expect(response.body).to match(/id="events".*Tuesday rehearsal.*Are you coming\?.*Sunday service.*Are you coming\?/m)
        expect(response.body.scan("Are you coming?").size).to eq 2
      end

      # WHY: GHI-729 AC3. A maybe is asked until it is a yes or a no, with the maybe still lit.
      it "puts the question under a maybe, with Maybe as the current answer" do
        member = create(:member, :active)
        create(:registration, event: confirmed_event(member, days: 5), member:, answer: :maybe)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include "Are you coming?"
        expect(Nokogiri::HTML(response.body).css("button[aria-current='true']").map { it.text.strip }).to eq [ "Maybe" ]
      end

      # WHY: GHI-729 AC4. The row's own answer is an icon and nothing else, so what it carries is the icon's name.
      it "shows a yes and a no as an icon on a compact row, with nothing to answer" do
        member = create(:member, :active)
        create(:registration, event: confirmed_event(member, days: 5), member:, answer: :yes)
        create(:registration, event: confirmed_event(member, days: 7), member:, answer: :no)
        sign_in_as(member.user)

        get group_events_path(member.group)

        rows = Nokogiri::HTML(response.body).css("#events li")
        expect(rows.map { [ it.at_css("svg[aria-label^='you said']")&.[]("aria-label"), it.css("form").size ] }).to eq [ [ "you said yes", 0 ], [ "you said no", 0 ] ]
      end

      # WHY: a paused member may not answer, so the row says where they stand rather than asking.
      it "shows a paused member's maybe and unanswered registration as icons, with nothing to answer" do
        member = create(:member, :paused)
        create(:registration, event: confirmed_event(member, days: 5), member:, answer: :maybe)
        create(:registration, event: confirmed_event(member, days: 7), member:, answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group)

        rows = Nokogiri::HTML(response.body).css("#events li")
        expect(rows.map { [ it.css("svg[aria-label='you said maybe'], svg[aria-label='unanswered']").map { |icon| icon["aria-label"] }, it.css("form").size ] }).to eq [ [ [ "you said maybe" ], 0 ], [ [ "unanswered" ], 0 ] ]
      end
    end

    # A negative offset is what makes an event past: `confirmed_event` reads `days:` as a distance
    # from now in either direction, and an event that started nine days ago ended eight days and
    # twenty-two hours ago, which is what `Event.past` reads.
    context "when the past list is requested" do
      it "lists the group's past events newest first" do
        member = create(:member, :active)
        confirmed_event(member, days: 2, name: "Tuesday rehearsal")
        confirmed_event(member, days: -9, name: "Spring concert")
        confirmed_event(member, days: -2, name: "Summer gig")
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to match(/Summer gig.*Spring concert/m)
        expect(response.body).not_to include "Tuesday rehearsal"
      end

      # An event that has ended and that nobody concluded is still worth a roster, so the question
      # is put here too - in the tense the event is in. Both halves in one example: the past
      # tense present and the present tense absent, since a screen saying neither would satisfy
      # either assertion alone.
      it "puts the question in the past tense under an event that has ended" do
        member = create(:member, :active)
        over = confirmed_event(member, days: -9, name: "Spring concert")
        create(:registration, event: over, member:, answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to include "Spring concert", "Did you go?"
        expect(response.body).not_to include "Are you coming?"
      end

      it "puts no question under an event somebody has concluded" do
        member = create(:member, :active)
        over = create(:event, group: member.group, creator: member, status: :concluded,
          name: "Summer gig", starts_at: 9.days.ago, ends_at: 9.days.ago + 2.hours)
        create(:registration, event: over, member:, answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to include "Summer gig"
        expect(response.body).not_to include "Did you go?", "Are you coming?"
      end

      # WHY: GHI-538 AC5.
      # Once an event has ended, whoever has not said yes or no is asked whether they went, asked before it or not.
      it "puts whether they went under every unanswered row, with yes and no only" do
        member = create(:member, :active)
        unasked = confirmed_event(member, days: -9, name: "Spring concert")
        requested = confirmed_event(member, days: -6, name: "Summer gig")
        create(:registration, event: unasked, member:, answer: :unanswered)
        create(:registration, event: requested, member:, answer: :unanswered, answer_requested_at: 7.days.ago)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body.scan("Did you go?").size).to eq 2
        expect(response.body).to include %(name="registration[answer]" value="yes"), %(name="registration[answer]" value="no")
        expect(response.body).not_to include %(name="registration[answer]" value="maybe")
      end

      # The maybe is written the day before the event started, because an ended event takes no maybe.
      it "puts the question again to whoever said maybe before the event" do
        member = create(:member, :active)
        unsure = confirmed_event(member, days: -3, name: "Autumn fair")
        travel_to(unsure.starts_at - 1.day) { create(:registration, event: unsure, member:, answer: :maybe) }
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to include "Autumn fair", "Did you go?"
        expect(response.body).not_to include %(name="registration[answer]" value="maybe")
      end

      it "leaves a yes given before the event standing, with no second question" do
        member = create(:member, :active)
        over = confirmed_event(member, days: -9, name: "Spring concert")
        create(:registration, event: over, member:, answer: :yes)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to include "Spring concert", "you said yes"
        expect(response.body).not_to include "Did you go?"
      end

      # WHY: a scope naming no list is the upcoming list, which is what keeps a mistyped URL a screen rather than an error, with the open tab agreeing with what is under it.
      it "reads an unknown scope as the upcoming list" do
        member = create(:member, :active)
        confirmed_event(member, days: -2, name: "Summer gig")
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "sideways")

        expect(Nokogiri::HTML(response.body).at_css("nav[aria-label='Event lists'] a[aria-current=page]").text).to eq "Upcoming (0)"
        expect(response.body).not_to include "Summer gig"
      end
    end

    context "when a member holding no role opens To do" do
      # WHY: GHI-502 AC1 and AC2. A member holding no role opens To do and finds the question put to them, and none of the events waiting on whoever runs the group's events.
      it "lists on To do the event asking the member for a response" do
        member = create(:member, :active)
        confirmed_event(member, days: -2, name: "Summer gig")
        create(:registration, member:, event: confirmed_event(member, days: 3, name: "Advent concert"), answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "to_do")

        expect(Nokogiri::HTML(response.body).at_css("nav[aria-label='Event lists'] a[aria-current=page]").text).to eq "To do (1)"
        expect([ response.body.include?("Advent concert"), response.body.include?("Summer gig") ]).to eq [ true, false ]
      end

      # WHY: GHI-729 AC3 and AC4. No request has gone to anybody: an unanswered and a maybe are on To do, a yes and a no are not.
      it "lists on To do the events the member is unanswered or said maybe on, with no request sent" do
        member = create(:member, :active)
        { "Advent concert" => :unanswered, "Winter gala" => :maybe, "Carol service" => :yes, "New year gig" => :no }.each.with_index(3) do |(name, answer), days|
          create(:registration, member:, event: confirmed_event(member, days:, name:), answer:)
        end
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "to_do")

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("nav[aria-label='Event lists'] a[aria-current=page]").text).to eq "To do (2)"
        expect(html.css("#events li a.link").map { it.text.strip }).to eq [ "Advent concert", "Winter gala" ]
      end

      # WHY: GHI-502 Q1 on #526. A paused member may not answer, so the question put to them is not theirs to do.
      it "says there is nothing to do for a paused member asked for a response" do
        member = create(:member, :paused)
        create(:registration, member:, event: confirmed_event(member, days: 3, name: "Advent concert"), answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "to_do")

        expect([ Nokogiri::HTML(response.body).at_css("nav[aria-label='Event lists'] a[aria-current=page]")&.text, response.body.include?("Nothing to do.") ]).to eq [ "To do (0)", true ]
      end
    end

    context "when the events on a list carry registrations" do
      # WHY: GHI-527 AC1, GHI-729 AC6. The row draws the next-up card's own line, its tags in the card's order and inks.
      it "draws on an owner's To do the Who's coming tags the next-up card draws" do
        actor = create(:member, :active, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :unanswered)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        tags = whos_coming_line(Nokogiri::HTML(response.body), event).xpath(".//span[svg[@role='img']]").map { [ it.at_css("svg")["aria-label"], it.text.strip, it["class"].split & EventsHelper::ANSWER_INKS.values ] }
        expect(tags).to eq [ [ "yes", "2", [ "text-success" ] ], [ "maybe", "0", [ "text-warning" ] ], [ "no", "0", [ "text-error" ] ], [ "unanswered", "2", [] ] ]
      end

      # WHY: GHI-603 AC5. The card's line for an event nobody has answered: the unanswered tag holds the list.
      it "draws on an owner's To do every tag, the unanswered one holding the list, while nobody has answered" do
        actor = create(:member, :active, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :unanswered)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(whos_coming_tags(Nokogiri::HTML(response.body), event)).to eq [ [ "yes", "0" ], [ "maybe", "0" ], [ "no", "0" ], [ "unanswered", "2" ] ]
      end

      # WHY: GHI-603 AC5. An event nobody is on still draws the line, every tag at zero, as on the card.
      it "draws on an owner's To do every tag at zero for an event nobody is on" do
        actor = create(:member, :active, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(whos_coming_tags(Nokogiri::HTML(response.body), event)).to eq [ [ "yes", "0" ], [ "maybe", "0" ], [ "no", "0" ], [ "unanswered", "0" ] ]
      end

      # WHY: GHI-527 Q3. Nothing in a row's middle column is led by an icon, so the line starts with its words, where the card's starts with the people icon.
      it "leads an owner's To do line with its words, not the card's people icon" do
        actor = create(:member, :active, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(whos_coming_line(Nokogiri::HTML(response.body), event).element_children.first.name).to eq "span"
      end

      # WHY: GHI-527 AC1. The other two columns that may edit the group's events, the owner being proven above.
      it "draws the line on an administrator's To do" do
        actor = create(:member, :active, :administrator)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(whos_coming_line(Nokogiri::HTML(response.body), event)).to be_present
      end

      # WHY: GHI-527 AC1.
      it "draws the line on an events administrator's To do" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, :from_the_past, group: actor.group, creator: actor, status: :confirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect(whos_coming_line(Nokogiri::HTML(response.body), event)).to be_present
      end

      # WHY: GHI-527 AC3. A member holding no role has a row on To do, the question put to them, and no line under it.
      it "draws no line on the To do of a member holding no role" do
        actor = create(:member, :active)
        event = confirmed_event(actor, days: 3)
        create(:registration, member: actor, event:, answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC3. A members administrator's role reaches no event, so their To do is a plain member's.
      it "draws no line on the To do of a members administrator" do
        actor = create(:member, :active, :members_administrator)
        event = confirmed_event(actor, days: 3)
        create(:registration, member: actor, event:, answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC3. A manager may edit only the events they manage, so the waiting one they manage is on their To do without the line.
      it "draws no line on the To do of an event's manager" do
        actor = create(:member, :active)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, manager: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC3. Editing is a write a paused owner is refused, so a waiting event that would carry the line is not on their To do at all, which is how no line reaches them.
      it "lists no waiting event, so no line, on the To do of a paused owner" do
        actor = create(:member, :paused, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "to_do")

        expect([ Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(event)}"), response.body.include?("Nothing to do.") ]).to eq [ nil, true ]
      end

      # WHY: GHI-527 AC4. The line belongs to To do alone, so an owner's Upcoming row carries none.
      it "draws no line on an owner's Upcoming" do
        actor = create(:member, :active, :owner)
        event = confirmed_event(actor, days: 3)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group)

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC4.
      it "draws no line on an owner's Past" do
        actor = create(:member, :active, :owner)
        event = confirmed_event(actor, days: -3)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "past")

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC4.
      it "draws no line on an owner's Canceled" do
        actor = create(:member, :active, :owner)
        event = create(:event, :from_the_future, group: actor.group, creator: actor, status: :confirmed)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :yes)
        event.update!(status: :canceled)
        sign_in_as(actor.user)

        get group_events_path(actor.group, scope: "canceled")

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("##{ActionView::RecordIdentifier.dom_id(event)}").present?, whos_coming_line(html, event).present? ]).to eq [ true, false ]
      end

      # WHY: GHI-527 AC5. Every row's line is tallied from the registrations the list preloads, so the registrations table is read once, by that preload, however many rows there are.
      it "reads the registrations once for an owner's To do of three events" do
        actor = create(:member, :active, :owner)
        create(:registration, event: create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed), member: create(:member, :active, group: actor.group), answer: :yes)
        create(:registration, event: create(:event, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed), member: create(:member, :active, group: actor.group), answer: :no)
        create(:registration, event: create(:event, :from_the_past, group: actor.group, creator: actor, status: :confirmed), member: create(:member, :active, group: actor.group), answer: :yes)
        sign_in_as(actor.user)
        statements = []

        ActiveSupport::Notifications.subscribed(->(*, payload) { statements << payload[:sql] }, "sql.active_record") do
          get group_events_path(actor.group, scope: "to_do")
        end

        # WHY: a statement whose first FROM is the registrations table reads it on its own account, where an events query reading it in a subquery does not.
        expect(statements.grep(/\ASELECT (?:(?! FROM ).)* FROM "registrations"/)).to contain_exactly(/WHERE "registrations"\."event_id" IN/)
      end
    end

    context "when the URL carries a filter" do
      # WHY: #460 AC10. The URL is the only place a filter lives, so a link shows what it names.
      it "lists what the URL's filter keeps" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert", category: :gig)
        confirmed_event(member, days: 4, name: "Section rehearsal", category: :rehearsal)
        sign_in_as(member.user)

        get group_events_path(member.group, category: %w[ gig ])

        expect([ response.body.include?("Advent concert"), response.body.include?("Section rehearsal") ]).to eq [ true, false ]
      end

      # WHY: #460 AC9. Nothing is remembered, so a plain visit after a filtered one opens on Upcoming with no filters.
      it "opens a later visit without a filter on Upcoming with nothing on" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert", category: :gig)
        confirmed_event(member, days: 4, name: "Section rehearsal", category: :rehearsal)
        sign_in_as(member.user)
        get group_events_path(member.group, scope: "past", category: %w[ gig ])

        get group_events_path(member.group)

        page = Nokogiri::HTML(response.body)
        expect([ response.body.include?("Section rehearsal"), page.at_css("nav[aria-label='Event lists'] a[aria-current=page]").text, page.css("a[aria-label^='Remove ']").size ]).to eq [ true, "Upcoming (2)", 0 ]
      end

      # WHY: #460 AC11. A category the sheet does not offer narrows nothing.
      it "ignores a category the list does not offer" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert", category: :gig)
        sign_in_as(member.user)

        get group_events_path(member.group, category: %w[ party ])

        expect(response.body).to include "Advent concert"
      end

      # WHY: a filtered list that keeps nothing says the filters hid everything, since "Nothing coming up." would be untrue while events are coming up.
      it "says no events match when the URL's filter keeps none" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Section rehearsal", category: :rehearsal)
        sign_in_as(member.user)

        get group_events_path(member.group, category: %w[ gig ])

        expect([ response.body.include?("No events match these filters."), response.body.include?("Nothing coming up.") ]).to eq [ true, false ]
      end

      # WHY: #461 AC2. The URL is read off the group home's gig card rather than written here, so the example follows the link the member presses.
      it "opens the gig card's link on Upcoming filtered to gigs, with a removable Gig chip" do
        member = create(:member, :active)
        confirmed_event(member, days: 3, name: "Advent concert", category: :gig)
        confirmed_event(member, days: 4, name: "Section rehearsal", category: :rehearsal)
        sign_in_as(member.user)
        get group_path(member.group)
        href = Nokogiri::HTML(response.body).at_xpath("//a[starts-with(normalize-space(), 'All upcoming gigs')]")&.[](:href)
        expect(href).not_to be_nil

        get href

        page = Nokogiri::HTML(response.body)
        expect([ response.body.include?("Advent concert"), response.body.include?("Section rehearsal"), page.at_css("nav[aria-label='Event lists'] a[aria-current=page]").text, page.css("a[aria-label^='Remove ']").map { it["aria-label"] } ]).to eq [ true, false, "Upcoming (1)", [ "Remove Gig" ] ]
      end
    end

    # WHY: `confirmed_event` and then the status, because a registration takes an answer only while its event is open to answers, so a member answers before the event is called off.
    context "when the canceled list is requested" do
      it "lists the group's canceled events newest first, whatever their dates" do
        member = create(:member, :active)
        confirmed_event(member, days: 2, name: "Tuesday rehearsal")
        confirmed_event(member, days: -9, name: "Spring concert").update!(status: :canceled)
        confirmed_event(member, days: 4, name: "Autumn gig").update!(status: :canceled)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "canceled")

        expect(response.body).to match(/Autumn gig.*Spring concert/m)
        expect(response.body).not_to include "Tuesday rehearsal"
      end

      it "shows the answer a member gave" do
        member = create(:member, :active)
        answered = confirmed_event(member, days: -9, name: "Spring concert")
        create(:registration, event: answered, member:, answer: :yes)
        answered.update!(status: :canceled)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "canceled")

        expect(response.body).to include "Spring concert", "you said yes"
      end

      it "puts no question on an ended event to a member asked for a response" do
        member = create(:member, :active)
        asked = confirmed_event(member, days: -9, name: "Spring concert")
        create(:registration, event: asked, member:, answer: :unanswered)
        asked.update!(status: :canceled)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "canceled")

        expect(response.body).to include "Spring concert"
        expect(response.body).not_to include "Did you go?"
      end

      it "puts no question on an event still ahead to a member asked for a response" do
        member = create(:member, :active)
        asked = confirmed_event(member, days: 9, name: "Autumn gig")
        create(:registration, event: asked, member:, answer: :unanswered)
        asked.update!(status: :canceled)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "canceled")

        expect(response.body).to include "Autumn gig"
        expect(response.body).not_to include "Are you coming?"
      end
    end

    # The gap the two scopes left between them.
    context "when an event is under way" do
      it "keeps it on the upcoming list" do
        member = create(:member, :active)
        running = running_event(member)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include %(id="#{ActionView::RecordIdentifier.dom_id(running)}")
      end

      it "keeps it off the past list" do
        member = create(:member, :active)
        running = running_event(member)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).not_to include %(id="#{ActionView::RecordIdentifier.dom_id(running)}")
      end
    end

    # The empty state, one sentence per list, asserted both ways round: the positive alone was
    # satisfied by a screen carrying both sentences, and the negative alone by a screen carrying
    # neither. Swapping the two literals reddens both examples, which is the mutation the pair
    # exists for.
    context "when the group has nothing on the list being requested" do
      # WHY: #457 AC3, the empty sentence stands on whether the list has rows, with no card left to stand in for them.
      it "says nothing is coming up on an empty upcoming list" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include "Nothing coming up."
        expect(response.body).not_to include "No past events."
      end

      it "says there are no past events on an empty past list" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "past")

        expect(response.body).to include "No past events."
        expect(response.body).not_to include "Nothing coming up."
      end

      it "says there are no canceled events on an empty canceled list" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_events_path(member.group, scope: "canceled")

        expect(response.body).to include "No canceled events."
        expect(response.body).not_to include "Nothing coming up."
      end
    end

    # The other half of `open_to_answers?`'s status test. An unconfirmed event is on the list and is
    # still ahead, so it does put the question: nobody has called it off, and gauging who would come is most of
    # what an unconfirmed event is for. Without this the `unconfirmed?` term is a one-token deletion
    # nothing catches.
    context "when the group's only upcoming event is unconfirmed and the reader's response is requested" do
      it "puts the question under its row" do
        member = create(:member, :active)
        pencilled = create(:event, group: member.group, creator: member, status: :unconfirmed,
          name: "Extra rehearsal", starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event: pencilled, member:, answer: :unanswered)
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include "Extra rehearsal", "Are you coming?"
      end
    end

    context "when the group's only upcoming event has been called off" do
      it "leaves it off the list and says nothing is coming up" do
        member = create(:member, :active)
        create(:event, :from_the_future, group: member.group, creator: member, status: :canceled, name: "Autumn gig")
        sign_in_as(member.user)

        get group_events_path(member.group)

        expect(response.body).to include "Nothing coming up."
        expect(response.body).not_to include "Autumn gig"
      end
    end
  end

  describe "GET /groups/:group_id/events/:id" do
    # Frame 4c: a pushed screen's title stands in the header beside the back chevron, in the group name's place, and with the name go the switcher and the pencil that belong to it.
    it "titles the header Event, beside the back chevron, in the group name's place" do
      owner = create(:member, :active, :owner, group: create(:group, name: "Riverside Choir"))
      create(:member, user: owner.user, group: create(:group))
      event = create(:event, group: owner.group, creator: owner)
      sign_in_as(owner.user)

      get group_event_path(event.group, event)

      header = Nokogiri::HTML(response.body).at_css("header")
      expect([ header.at_css("h1")&.text, header.at_css("a[aria-label='Back']")&.[]("href"), header.text.include?("Riverside Choir") ]).to eq [ "Event", group_events_path(event.group), false ]
    end

    # WHY: GHI-522 AC5 and AC8. One link holds the name and the short address, so a member cannot press one line and land somewhere else than on the other; the country comes from comparing the place with the group's own address.
    it "links the place's name and short address, the country of a place abroad included, to the map as one link" do
      group = create(:group, address: create(:address, country_code: "HR"))
      member = create(:member, :active, group:)
      place = create(:address, name: "Community Hall", street_name: "Obala", building_number: "14", postal_code: "1000", city: "Ljubljana", country_code: "SI")
      event = create(:event, group:, creator: member, address: place)
      sign_in_as(member.user)

      get group_event_path(group, event)

      links = Nokogiri::HTML(response.body).css("main a[target='_blank']")
      expect(links.map { [ it.text.squish, it["href"] ] }).to eq [ [ "Community Hall Obala 14, Ljubljana, SI", "https://www.google.com/maps/search/?api=1&query=Community+Hall%2C+Obala%2C+14%2C+Ljubljana%2C+SI" ] ]
    end

    # WHY: GHI-522 AC10.
    it "draws a place with just a name as plain text" do
      member = create(:member, :active)
      event = create(:event, group: member.group, creator: member, address: create(:address, name: "Community Hall"))
      sign_in_as(member.user)

      get group_event_path(event.group, event)

      expect(page_text(response.body)).to include "Community Hall"
      expect(Nokogiri::HTML(response.body).css("main a[target='_blank']")).to be_empty
    end

    # WHY: GHI-522 AC10. The short address has no postcode, so this link is the name alone.
    it "links the name alone for a place with a postcode and no street or city" do
      member = create(:member, :active)
      event = create(:event, group: member.group, creator: member, address: create(:address, name: "Community Hall", postal_code: "10000"))
      sign_in_as(member.user)

      get group_event_path(event.group, event)

      expect(Nokogiri::HTML(response.body).css("main a[target='_blank'] span").map { it.text.squish }).to eq [ "Community Hall" ]
    end

    # The header's tabs stay on a form, out of its way from the breakpoint up, while the dock a phone pins to the bottom leaves it, so it never crowds the form's buttons or the keyboard.
    it "keeps the header's tabs on the edit form and leaves the dock off it" do
      owner = create(:member, :active, :owner)
      event = create(:event, group: owner.group, creator: owner)
      sign_in_as(owner.user)

      get edit_group_event_path(event.group, event)

      html = Nokogiri::HTML(response.body)
      expect([ html.css("header a[aria-label='Events']").size, html.css(".dock").size ]).to eq [ 1, 0 ]
    end

    # A screen pushed from the event goes back to it rather than to the events list: editing it, copying it and adding someone to it.
    it "takes the back chevron from editing the event back to the event" do
      owner = create(:member, :active, :owner)
      event = create(:event, group: owner.group, creator: owner)
      sign_in_as(owner.user)

      get edit_group_event_path(event.group, event)

      expect(Nokogiri::HTML(response.body).at_css("header a[aria-label='Back']")&.[]("href")).to eq group_event_path(event.group, event)
    end

    it "takes the back chevron from duplicating the event back to the event" do
      owner = create(:member, :active, :owner)
      event = create(:event, group: owner.group, creator: owner)
      sign_in_as(owner.user)

      get duplicate_group_event_path(event.group, event)

      expect(Nokogiri::HTML(response.body).at_css("header a[aria-label='Back']")&.[]("href")).to eq group_event_path(event.group, event)
    end

    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        get group_event_path(event.group, event)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        event = create(:event)
        sign_in_as(create(:user))

        get group_event_path(event.group, event)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an active member" do
      it "shows the event page" do
        event = create(:event)
        sign_in_as(event.creator.user)

        get group_event_path(event.group, event)

        expect(response).to have_http_status :ok
      end

      # WHY: GHI-604 AC3, a member holding no role may not fill the list.
      it "offers no list filling button on a list nobody is on" do
        event = create(:event)
        member = create(:member, :active, group: event.group)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include event.name
        expect(response.body).not_to include "Request response from all active members", "Reserve a spot for every active member"
      end
    end

    context "when signed in as a paused member" do
      it "shows the event page" do
        event = create(:event)
        member = create(:member, :paused, group: event.group)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(response).to have_http_status :ok
      end

      # A paused owner keeps read and loses every write, so the roles they hold must not bring the
      # controls back: each is checked against a write rule, which the paused pre-check refuses first.
      it "draws the roster with nothing to press, whatever roles they hold" do
        member = create(:member, :paused, :owner)
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Ben Cole"
        expect(response.body).not_to include "Yes for Ben Cole"
        expect(response.body).not_to include "Request a response from Ben Cole", "Request response for every reserved spot"
      end

      it "offers neither Duplicate nor Edit" do
        member = create(:member, :paused, :owner)
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Tuesday rehearsal"
        expect(response.body).not_to include %(aria-label="Duplicate"), %(aria-label="Edit")
      end

      # The day before `detailed_event`, since an event that has ended takes no `maybe`.
      it "draws no answer row for their own registration" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :paused)
          event = detailed_event(member, reader_answer: :maybe)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to include "Who’s coming"
          expect(page_text(response.body)).not_to include "Are you coming?"
        end
      end

      # WHY: GHI-538 AC4. An unanswered member is asked on the event screen, but a paused member may not answer it.
      it "draws no answer row for their own unanswered registration" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :paused)
          event = detailed_event(member, reader_answer: :unanswered)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to include "Who’s coming"
          expect(page_text(response.body)).not_to include "Are you coming?"
        end
      end
    end

    context "when signed in as an inactive member" do
      it "returns 404, exactly like a non-member" do
        event = create(:event)
        member = create(:member, :inactive, group: event.group)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      # WHY: GHI-523 AC2. An owner oversees the list, so a member who has left keeps their roster link.
      it "links a member who has left on the roster to their screen" do
        owner = create(:member, :active, :owner)
        gone = create(:member, :inactive, group: owner.group, user: create(:user, :with_full_profile, first_name: "Dora", last_name: "Eck"))
        event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member: gone, answer: :yes)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        names = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(gone.registrations.sole, :roster)} td:first-child a[href='#{group_member_path(event.group, gone)}']")
        expect(names.map(&:text)).to eq [ "Dora Eck" ]
      end

      it "draws the event's facts under the pushed title" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(headings(response.body)).to include "Event"
        expect(page_text(response.body)).to include "Tuesday rehearsal", "Confirmed rehearsal", "Wed 2 Sep · 19:00–21:00", "Community Hall"
        expect(page_text(response.body)).to include "Managed by Ben C. · Created by Alice B.", "Bring the new folders."
      end

      it "offers Duplicate and Edit in the title row" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include duplicate_group_event_path(event.group, event), %(aria-label="Duplicate")
        expect(response.body).to include edit_group_event_path(event.group, event), %(aria-label="Edit")
      end

      # The day before `detailed_event`, since an event that has ended offers no Maybe pill.
      it "draws the answer pills on every roster row" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          owner = create(:member, :active, :owner)
          event = detailed_event(owner)
          sign_in_as(owner.user)

          get group_event_path(event.group, event)

          expect(response.body).to include "Yes for Ben Cole", "Maybe for Carla Duke", "No for Alice Bird"
        end
      end

      # After the end the pills are Yes and No, so a maybe given before the event has no pill to light, and the answer icon says where that row stands instead.
      it "offers yes and no on an ended event's roster, and an answer icon on a row that said maybe" do
        owner = create(:member, :active, :owner, user: create(:user, first_name: "Dora"))
        event = travel_to(Time.zone.parse("2026-09-01 12:00")) { detailed_event(owner, reader_answer: :maybe) }
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Yes for Ben Cole", "No for Ben Cole", %(title="Maybe")
        expect(response.body).not_to include "Maybe for Ben Cole", "Maybe for #{owner.full_name}"
      end

      # `Registration` refuses every answer on an event that is over, so a pill there is a control
      # certain to fail. Taking somebody off stays, since correcting a closed roster is still theirs.
      it "leaves the pills off the roster of a concluded event, and keeps the answers' icons" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        event.update!(status: :concluded)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).not_to include "Yes for Ben Cole"
        # With no pill lit to say where an answered row stands, the answer icon says it instead.
        expect(response.body).to include %(title="Yes")
      end

      # WHY: GHI-729 AC7 and N3.
      it "puts a plain paper plane on the row of a member never asked and the tinted one on a requested row, with no answer icon on either" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        fragment = Nokogiri::HTML(response.body)
        ben, carla = [ "Ben Cole", "Carla Duke" ].map { fragment.at_xpath("//tr[td[normalize-space()='#{it}']]") }
        expect([ ben, carla ].map { it.css("svg[role='img']").size }).to eq [ 0, 0 ]
        expect(ben.at_css("button[aria-label^='Request a response from Ben Cole']")["class"]).to include "text-icon-muted"
        expect(carla.at_css("button[aria-label='Response requested from Carla Duke']")["class"]).to include "text-info"
      end

      # The tally's colours: the chosen answer in its status colour, every control not yet used in the muted icon ink.
      it "colours the roster's pills as the Who’s coming? tally does" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          owner = create(:member, :active, :owner)
          event = detailed_event(owner)
          sign_in_as(owner.user)

          get group_event_path(event.group, event)

          classes = Nokogiri::HTML(response.body).then { |html| [ "Yes for Alice Bird", "Maybe for Alice Bird" ].map { html.at_css("button[aria-label='#{it}']")["class"] } }
          expect(classes).to match [ include("text-success"), include("text-icon-muted") ]
        end
      end

      # WHY: #431 AC1, the tinted plane's dialog; that it opens and closes is the browser's, in `spec/system/event_detail_spec.rb`.
      it "gives a requested row's plane a dialog saying when the last request went out, with Send again submitting the plane and a Close" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner, requested_at: Time.zone.parse("2026-09-01 10:30"))
        sign_in_as(owner.user)

        travel_to(Time.zone.parse("2026-09-03 12:00")) { get group_event_path(event.group, event) }

        carla = Nokogiri::HTML(response.body).at_xpath("//tr[td[normalize-space()='Carla Duke']]")
        plane_form = carla.at_css("button[aria-label='Response requested from Carla Duke']").ancestors("form").first
        expect(carla.at_css("dialog").text.squish).to include "Ask Carla Duke again? The last request went out 2 days ago (1 Sep)."
        # WHY: a non-breaking space, so a phone never wraps the date between its day and its month.
        expect(carla.at_css("dialog").text).to include "(1 Sep)"
        expect(carla.at_xpath(".//dialog//button[normalize-space()='Send again']")["form"]).to eq plane_form["id"]
        expect(carla.at_css("dialog .modal-action form[method='dialog'] button").text.squish).to eq "Close"
      end

      # WHY: GHI-726 AC3.
      it "keeps the request's time in the dialog when something else writes to the row later" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner, requested_at: Time.zone.parse("2026-09-01 10:30"))
        travel_to(Time.zone.parse("2026-09-02 10:30")) { event.registrations.where.not(answer_requested_at: nil).sole.touch }
        sign_in_as(owner.user)

        travel_to(Time.zone.parse("2026-09-03 12:00")) { get group_event_path(event.group, event) }

        expect(Nokogiri::HTML(response.body).at_css("dialog[id^='request_again']").text.squish).to include "The last request went out 2 days ago (1 Sep)."
      end

      it "draws no dialog on the row of a member never asked, whose plane asks straight away" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        ben = Nokogiri::HTML(response.body).at_xpath("//tr[td[normalize-space()='Ben Cole']]")
        expect(ben.at_css("button[aria-label='Request a response from Ben Cole']")).to be_present
        expect(ben.at_css("dialog")).to be_nil
      end

      it "draws no paper plane on a paused member's unanswered row" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        dan = create(:member, :active, group: owner.group, user: create(:user, :with_full_profile, first_name: "Dan", last_name: "Ellis"))
        create(:registration, event:, member: dan, answer: :unanswered)
        dan.update!(status: :paused)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Dan Ellis"
        expect(response.body).to include "Request a response from Ben Cole"
        expect(response.body).not_to include "Request a response from Dan Ellis"
      end

      it "offers no paper plane and no Request response for every reserved spot on a concluded event" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        event.update!(status: :concluded)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Ben Cole"
        expect(response.body).not_to include "Request a response from Ben Cole", "Request response for every reserved spot"
      end

      it "offers Request response for every reserved spot while an active member was never asked" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Request response for every reserved spot", group_event_response_request_path(event.group, event)
      end

      # WHY: GHI-612 AC2. Ben and Dan hold reserved spots, Eve's is paused and Carla's response is already requested, so two members are asked.
      it "puts Request response for every reserved spot behind a sheet counting the active members holding a reserved spot" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        create(:registration, event:, member: create(:member, :active, group: owner.group, user: create(:user, :with_full_profile, first_name: "Dan", last_name: "Ellis")), answer: :unanswered)
        create(:registration, event:, member: create(:member, :paused, group: owner.group, user: create(:user, :with_full_profile, first_name: "Eve", last_name: "Frost")), answer: :unanswered)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Ask 2 members for a response?", "Send 2 requests"
      end

      # WHY: GHI-642 AC1. The switch posts with the trigger's own form, which the dialog stands outside.
      it "puts an Ask them by email switch, on, in Request response for every reserved spot's sheet" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#request_all_event_#{event.id}")
        switch = sheet.at_css("label input[type=checkbox][role=switch][name=email][value='1'][checked][form=request_all_event_#{event.id}_form]")
        expect(switch.ancestors("label").first.text.squish).to eq "Ask them by email"
      end

      # WHY: GHI-642 RF13. Firefox restores a checkbox across a reload onto the server's `data-email="true"`, so a sheet would read as emailing while it posts without; the suite's Chromium never restores one, so the attribute is what can be pinned.
      it "keeps the Ask them by email switch out of the browser's form restore" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        switch = Nokogiri::HTML(response.body).at_css("#request_all_event_#{event.id}_email")
        expect(switch["autocomplete"]).to eq "off"
      end

      # WHY: GHI-642 AC2. Both sentences and both labels are drawn, and the sheet starts on email; which pair shows as the switch moves is what a browser adds.
      it "draws Request response for every reserved spot's sheet starting on email, with its words for either way" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#request_all_event_#{event.id}")
        expect(sheet.at_css("[data-controller=email-switch]")["data-email"]).to eq "true"
        expect(sheet.text.squish).to include "Every active member holding a reserved spot gets an email asking for their response.", "Send 1 request",
          "Every active member holding a reserved spot will be able to answer, and the event shows on their To do. Nobody gets an email.", "Request without email"
      end

      it "offers Reserve a spot for every active member while an active member is off the list" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Reserve a spot for every active member", group_event_reservation_path(event.group, event)
      end

      it "offers no Reserve a spot for every active member once every active member is listed" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        owner.group.members.active.where.not(id: event.registrations.select(:member_id)).find_each { create(:registration, event:, member: it) }
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).not_to include "Reserve a spot for every active member"
      end

      it "offers no Request response for every reserved spot once every active member's response is requested" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        event.registrations.unanswered.update_all(answer_requested_at: Time.current)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include %(aria-label="Edit")
        expect(response.body).not_to include "Request response for every reserved spot"
      end

      # WHY: GHI-604 AC1.
      it "offers Request response from all active members after Reserve a spot for every active member on an open event nobody is on" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to match(/Reserve a spot for every active member.*Request response from all active members/)
        expect(response.body).to include group_event_list_filling_path(event.group, event)
      end

      # WHY: GHI-638 AC2. The owner and two more active members are asked, and the paused and the inactive member are not.
      it "puts Request response from all active members behind a sheet counting every active member" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        create_list(:member, 2, :active, group: owner.group)
        create(:member, :paused, group: owner.group)
        create(:member, :inactive, group: owner.group)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Ask 3 members for a response?", "Send 3 requests"
      end

      # WHY: GHI-642 AC1.
      it "puts an Ask them by email switch, on, in Request response from all active members' sheet" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#request_from_all_event_#{event.id}")
        switch = sheet.at_css("label input[type=checkbox][role=switch][name=email][value='1'][checked][form=request_from_all_event_#{event.id}_form]")
        expect(switch.ancestors("label").first.text.squish).to eq "Ask them by email"
      end

      # WHY: GHI-642 AC2.
      it "draws Request response from all active members' sheet starting on email, with its words for either way" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#request_from_all_event_#{event.id}")
        expect(sheet.at_css("[data-controller=email-switch]")["data-email"]).to eq "true"
        expect(sheet.text.squish).to include "Every active member gets a reserved spot and an email asking for their response.", "Send 2 requests",
          "Every active member gets a reserved spot, and the event shows on their To do. Nobody gets an email.", "Request without email"
      end

      # WHY: GHI-604 AC3.
      it "offers no Request response from all active members once anyone is on the list" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        create(:registration, event:, member: create(:member, :active, group: owner.group), answer: :yes)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Reserve a spot for every active member"
        expect(response.body).not_to include "Request response from all active members"
      end

      # WHY: GHI-604 N3, a paused member's spot keeps the list from being empty.
      it "offers no Request response from all active members on a list holding only a paused member's spot" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner)
        create(:registration, event:, member: create(:member, :paused, group: owner.group), answer: :unanswered)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Reserve a spot for every active member"
        expect(response.body).not_to include "Request response from all active members"
      end

      # WHY: GHI-604 AC3.
      it "offers no Request response from all active members on an event no longer open to answers" do
        owner = create(:member, :active, :owner)
        event = create(:event, group: owner.group, creator: owner, status: :concluded)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Reserve a spot for every active member"
        expect(response.body).not_to include "Request response from all active members"
      end

      it "states the tally in one line under the rows, above the buttons, with the paused and inactive members on the list" do
        owner = create(:member, :active, :owner)
        event = detailed_event(owner)
        create(:registration, event:, member: create(:member, :paused, group: owner.group))
        create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to match(/Carla Duke.*4 of 5 active members are on the list\. 1 paused member is on the list too\..*Reserve a spot for every active member/)
      end
    end

    # `events.creator_id` carries no foreign key and `Member#created_events` no `dependent:`, so
    # removing the member who created an event leaves the event pointing at nobody.
    context "when the event's creator has been removed from the group" do
      it "draws the event with the manager alone on the credits line" do
        member = create(:member, :active)
        event = detailed_event(member)
        event.creator.destroy!
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Managed by Ben C."
        expect(page_text(response.body)).not_to include "Created by"
      end
    end

    context "when signed in as a plain member" do
      # WHY: GHI-568 AC3, AC4.
      it "names a manager who has left without a link, and keeps the active creator's link" do
        member = create(:member, :active)
        creator = create(:member, :active, group: member.group, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
        manager = create(:member, :inactive, group: member.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
        event = create(:event, group: member.group, creator:, manager:)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        html = Nokogiri::HTML(response.body)
        expect(page_text(response.body)).to include "Managed by Ben C. · Created by Alice B."
        expect(html.css("a[href='#{group_member_path(event.group, manager)}']")).to be_empty
        expect(html.css("a[href='#{group_member_path(event.group, creator)}']").map(&:text)).to eq [ "Alice B." ]
      end

      # WHY: GHI-523 AC1, AC2 and AC4. The roster names each member in full, clamped at two lines, so the name links to the member's screen, which draws it whole, and carries it whole in its title.
      it "links each roster name to its member's screen, titled with the full name" do
        member = create(:member, :active)
        event = detailed_event(member)
        ben = event.group.members.joins(user: :profile).find_by!(user_profiles: { first_name: "Ben" })
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        names = Nokogiri::HTML(response.body).css("tr[id^='roster_'] td:first-child a").map { [ it.text, it["title"], it["href"] ] }
        expect(names).to include [ "Ben Cole", "Ben Cole", group_member_path(event.group, ben) ]
      end

      # WHY: GHI-523 AC2. A member who has left has a screen only the members who oversee the list may open, so to anyone else their roster name is plain text, clamped all the same.
      it "names a member who has left on the roster without a link" do
        member = create(:member, :active)
        gone = create(:member, :inactive, group: member.group, user: create(:user, :with_full_profile, first_name: "Dora", last_name: "Eck"))
        event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member: gone, answer: :yes)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        html = Nokogiri::HTML(response.body)
        expect(html.css("##{ActionView::RecordIdentifier.dom_id(gone.registrations.sole, :roster)} td:first-child span[title]").map(&:text)).to eq [ "Dora Eck" ]
        expect(html.css("a[href='#{group_member_path(event.group, gone)}']")).to be_empty
      end

      # The owner's rows with every control gone: the order is `Event#roster`'s, asserted here only as far as that this screen draws it.
      # WHY: GHI-729 AC7.
      # WHY: GHI-523 AC5, which clamps each name without changing the order.
      it "draws the same rows in roster order as the answers' icons, with nothing to press and the question mark on an unanswered row" do
        member = create(:member, :active, user: create(:user, first_name: "Dora"))
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to match(/Alice Bird.*Ben Cole.*Carla Duke/)
        rows = [ "Alice Bird", "Ben Cole", "Carla Duke" ].map { |name| Nokogiri::HTML(response.body).at_xpath("//tr[td[normalize-space()='#{name}']]") }
        expect(rows.map { |row| row.css("svg[role='img']").map { it["aria-label"] } }).to eq [ [ "Yes" ], [ "Unanswered" ], [ "Unanswered" ] ]
        expect(response.body).not_to include "Yes for Ben Cole"
        expect(response.body).not_to include "Yes for #{member.full_name}", "Request a response from Ben Cole", "Request response for every reserved spot", "Reserve a spot for every active member"
      end

      it "draws the list by status when the reader last chose it, with the Response header marked sorted" do
        member = create(:member, :active, user: create(:user, :with_full_profile, first_name: "Zoe", last_name: "Young"))
        event = detailed_event(member)
        sign_in_as(member.user)
        cookies[:roster_order] = "status"

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to match(/Alice Bird.*Zoe Young.*Ben Cole.*Carla Duke/)
        expect(Nokogiri::HTML(response.body).css("th[aria-sort='ascending']").map { it.text.strip }).to eq [ "Response" ]
      end

      it "draws the list in reverse when the reader last chose descending, with the header marked so, and offers ascending on its next press" do
        member = create(:member, :active)
        event = detailed_event(member)
        sign_in_as(member.user)
        cookies[:roster_order] = "name"
        cookies[:roster_descending] = "true"

        get group_event_path(event.group, event)

        fragment = Nokogiri::HTML(response.body)
        expect(page_text(response.body)).to match(/Carla Duke.*Ben Cole.*Alice Bird/)
        expect(fragment.css("th[aria-sort='descending']").map { it.text.strip }).to eq [ "Name" ]
        expect(fragment.css("th[aria-sort] input[name='descending']").map { it["value"] }).to eq [ "false" ]
      end

      it "offers descending on the next press of the sorted header, and ascending on the other" do
        member = create(:member, :active)
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).css("th input[name='descending']").map { it["value"] }).to eq %w[ true false ]
      end

      it "draws the list by name for an order the list does not offer, with the Name header marked sorted" do
        member = create(:member, :active)
        event = detailed_event(member)
        sign_in_as(member.user)
        cookies[:roster_order] = "created_at"

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to match(/Alice Bird.*Ben Cole.*Carla Duke/)
        expect(Nokogiri::HTML(response.body).css("th[aria-sort='ascending']").map { it.text.strip }).to eq [ "Name" ]
      end

      # WHY: GHI-538 AC1. The day before `detailed_event`, so the member is asked before anybody has requested a response.
      it "puts the question to an unanswered member on an upcoming event, with yes, maybe and no" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :unanswered)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to include "Are you coming?"
          expect(response.body).to include %(action="#{group_event_registration_path(event.group, event, event.registration_for(member))}")
          expect(response.body).to include %(name="registration[answer]" value="yes"), %(name="registration[answer]" value="maybe"), %(name="registration[answer]" value="no")
        end
      end

      # WHY: GHI-538 AC5.
      # `detailed_event` has ended, so an unanswered reader is asked whether they went.
      it "puts whether they went to an unanswered member, with yes and no only" do
        member = create(:member, :active)
        event = detailed_event(member, reader_answer: :unanswered)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Did you go?"
        expect(response.body).to include %(name="registration[answer]" value="yes"), %(name="registration[answer]" value="no")
        expect(response.body).not_to include %(name="registration[answer]" value="maybe")
      end

      # WHY: GHI-729 AC4. The question stays once it is answered and the lit button is the answer, since a member holding no role changes an answer nowhere else.
      it "keeps the question on an upcoming event once it is answered, with the yes lit" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :yes)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to include "Are you coming?"
          expect(Nokogiri::HTML(response.body).css("button[aria-current='true']").map { it.text.strip }).to eq [ "Yes" ]
          expect(response.body).to include %(name="registration[answer]" value="yes"), %(name="registration[answer]" value="maybe"), %(name="registration[answer]" value="no")
        end
      end

      it "keeps a yes given before the event as the answer once it has ended, with no maybe beside it" do
        member = create(:member, :active)
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Did you go?"
        expect(Nokogiri::HTML(response.body).css("button[aria-current='true']").map { it.text.strip }).to eq [ "Yes" ]
        expect(response.body).not_to include %(name="registration[answer]" value="maybe")
      end

      # `Registration` refuses every answer on a concluded event, so its screen puts no question.
      it "puts no question on an event somebody has concluded" do
        member = create(:member, :active)
        event = detailed_event(member, reader_answer: :unanswered)
        event.update!(status: :concluded)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Tuesday rehearsal"
        expect(page_text(response.body)).not_to include "Did you go?"
      end

      it "offers neither Duplicate nor Edit" do
        member = create(:member, :active)
        event = detailed_event(member)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Tuesday rehearsal"
        expect(response.body).not_to include %(aria-label="Duplicate"), %(aria-label="Edit")
      end

      # The reader's own answer stands on the page above the card that holds the counts and the roster they unfold.
      # The day before `detailed_event`, since an event that has ended takes no `maybe`.
      it "draws the answer row above the roster's card, outside it" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :maybe)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to match(/Are you coming\?.*Who’s coming.*active members are on the list/)
          expect(Nokogiri::HTML(response.body).css(".card").map(&:text).join).not_to include "Are you coming?"
        end
      end

      # The tags alone, on the same row as the heading that says what they count.
      it "draws the tally's tags right after the Who’s coming heading" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :unanswered)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          row = Nokogiri::HTML(response.body).at_css("details.collapse summary").element_children
          expect([ row[0].text.squish, row[1].at_css("[aria-label='yes']") ]).to match [ "Who’s coming?", be_present ]
        end
      end

      # WHY: GHI-603 AC6. With nobody answered, the summary still draws every tag, the unanswered one holding the list.
      it "draws every tag in the Who’s coming summary while nobody has answered" do
        member = create(:member, :active)
        event = create(:event, :from_the_future, group: member.group, status: :confirmed)
        create(:registration, event:, member:, answer: :unanswered)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(summary_tags(response.body)).to eq [ [ "yes", "0" ], [ "maybe", "0" ], [ "no", "0" ], [ "unanswered", "1" ] ]
      end

      # WHY: GHI-603 AC6. An event nobody is on still draws every tag in the summary, each at zero.
      it "draws every tag at zero in the Who’s coming summary while nobody is on the list" do
        member = create(:member, :active)
        event = create(:event, :from_the_future, group: member.group, status: :confirmed)
        sign_in_as(member.user)

        get group_event_path(event.group, event)

        expect(summary_tags(response.body)).to eq [ [ "yes", "0" ], [ "maybe", "0" ], [ "no", "0" ], [ "unanswered", "0" ] ]
      end

      # WHY: #473 AC5. The row is the roster's own toggle, so a link inside it would be a control nested in a control.
      it "draws the Who’s coming row with no link in it" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :unanswered)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          summary = Nokogiri::HTML(response.body).at_css("details.collapse summary")
          expect([ summary.at_css("[aria-label='yes']"), summary.css("a") ]).to match [ be_present, be_empty ]
        end
      end

      it "draws the count tags and the reader's own question" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          member = create(:member, :active)
          event = detailed_event(member, reader_answer: :unanswered)
          sign_in_as(member.user)

          get group_event_path(event.group, event)

          expect(response.body).to include %(aria-label="yes"), %(aria-label="maybe"), %(aria-label="no"), %(aria-label="unanswered")
          expect(page_text(response.body)).to include "Are you coming?"
        end
      end
    end

    # The manager's column of the events table: editing their event, filling its list and correcting
    # it, and nothing the three roles keep for themselves - copying it and deleting it.
    context "when signed in as the event's manager" do
      it "offers Edit, and no Duplicate, which the roles keep for themselves" do
        manager = create(:member, :active)
        event = detailed_event(manager)
        event.update!(manager:)
        sign_in_as(manager.user)

        get group_event_path(event.group, event)

        expect(response.body).to include %(aria-label="Edit")
        expect(response.body).not_to include %(aria-label="Duplicate")
      end

      # WHY: GHI-530 AC1. The roster's answer pills reach another member's row for the manager of the event.
      it "offers the answers on another member's row" do
        manager = create(:member, :active)
        event = detailed_event(manager)
        event.update!(manager:)
        sign_in_as(manager.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Yes for Ben Cole"
      end

      it "offers the paper plane and Request response for every reserved spot, because filling the event is the manager's job" do
        manager = create(:member, :active)
        event = detailed_event(manager)
        event.update!(manager:)
        create(:member, :active, group: manager.group)
        sign_in_as(manager.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Request a response from Ben Cole", "Request response for every reserved spot"
      end
    end

    # The two other columns the events table marks wherever it marks the owner, and the one role
    # column it leaves blank on every write row.
    context "when signed in as an administrator" do
      it "offers Duplicate and Edit" do
        actor = create(:member, :active, :administrator)
        event = detailed_event(actor)
        sign_in_as(actor.user)

        get group_event_path(event.group, event)

        expect(response.body).to include %(aria-label="Duplicate"), %(aria-label="Edit")
      end
    end

    context "when signed in as an events administrator" do
      it "offers Duplicate and Edit" do
        actor = create(:member, :active, :events_administrator)
        event = detailed_event(actor)
        sign_in_as(actor.user)

        get group_event_path(event.group, event)

        expect(response.body).to include %(aria-label="Duplicate"), %(aria-label="Edit")
      end

      it "draws the answer pills on another member's row" do
        actor = create(:member, :active, :events_administrator)
        event = detailed_event(actor)
        sign_in_as(actor.user)

        get group_event_path(event.group, event)

        expect(response.body).to include "Yes for Ben Cole"
      end

      # The day before `detailed_event`, since an event that has ended takes no `maybe`.
      it "draws the answer row for their own registration" do
        travel_to Time.zone.parse("2026-09-01 12:00") do
          actor = create(:member, :active, :events_administrator)
          event = detailed_event(actor, reader_answer: :maybe)
          sign_in_as(actor.user)

          get group_event_path(event.group, event)

          expect(page_text(response.body)).to include "Are you coming?"
        end
      end
    end

    context "when signed in as a members administrator" do
      it "offers nothing that changes the event or its roster" do
        actor = create(:member, :active, :members_administrator)
        event = detailed_event(actor)
        sign_in_as(actor.user)

        get group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Tuesday rehearsal"
        expect(response.body).not_to include %(aria-label="Duplicate"), %(aria-label="Edit")
        expect(response.body).not_to include "Yes for Ben Cole"
      end

      # WHY: GHI-568 AC3.
      it "keeps the link on the name of a manager who has left" do
        actor = create(:member, :active, :members_administrator)
        manager = create(:member, :inactive, group: actor.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
        event = create(:event, group: actor.group, creator: actor, manager:)
        sign_in_as(actor.user)

        get group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).css("a[href='#{group_member_path(event.group, manager)}']").map(&:text)).to eq [ "Ben C." ]
      end
    end
  end

  describe "GET /groups/:group_id/events/new" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get new_group_event_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get new_group_event_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an events administrator" do
      it "shows the new event page" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)

        get new_group_event_path(member.group)

        expect(response).to have_http_status :ok
      end

      it "picks reserving a spot for every active member" do
        actor = create(:member, :active, :events_administrator)
        sign_in_as(actor.user)

        get new_group_event_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("input[name='event[list_filling]'][checked]")["value"]).to eq "reserve"
      end

      # Frame 4e's names for the fields, which the locale gives the error messages too.
      it "names the fields the way the frames do, with the zone the times are typed in" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)

        get new_group_event_path(member.group)

        expect(response.body).to include ">Starts</label>", ">Ends</label>", ">Notes</label>", "Typed and shown in Europe/Zagreb"
        expect(response.body).to include %(aria-label="Unconfirmed"), %(aria-label="Gig"), "New address…", "Create event</button>"
      end

      # WHY: GHI-613 AC2. That Create opens it only while the request option is picked is `spec/system/event_form_spec.rb`'s.
      it "draws the request's confirm sheet, counting every active member and submitting the event form" do
        actor = create(:member, :active, :events_administrator)
        create(:member, :active, group: actor.group)
        create(:member, :paused, group: actor.group)
        sign_in_as(actor.user)

        get new_group_event_path(actor.group)

        html = Nokogiri::HTML(response.body)
        expect(page_text(html.at_css("dialog").to_html)).to include "Ask 2 members for a response?", "Create and send 2 requests"
        expect(html.at_css("form##{html.at_css("dialog .btn-primary")["form"]}")["action"]).to eq group_events_path(actor.group)
      end

      # WHY: GHI-647 AC1. The switch posts with the event form, which the dialog stands outside.
      it "puts an Ask them by email switch, on and success green, in the request's confirm sheet" do
        actor = create(:member, :active, :events_administrator)
        sign_in_as(actor.user)

        get new_group_event_path(actor.group)

        html = Nokogiri::HTML(response.body)
        switch = html.at_css("dialog label input[type=checkbox][role=switch][name=email][value='1'][checked].toggle-success")
        expect(switch.ancestors("label").first.text.squish).to eq "Ask them by email"
        expect(html.at_css("form##{switch["form"]}")["action"]).to eq group_events_path(actor.group)
      end

      # WHY: GHI-647 AC2. Both sentences and both labels are drawn, and the sheet starts on email; which pair shows as the switch moves is `spec/system/event_form_spec.rb`'s.
      it "draws the request's confirm sheet starting on email, with its words for either way" do
        actor = create(:member, :active, :events_administrator)
        create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get new_group_event_path(actor.group)

        sheet = Nokogiri::HTML(response.body).at_css("dialog")
        expect(sheet.at_css("[data-controller=email-switch]")["data-email"]).to eq "true"
        expect(sheet.text.squish).to include "Creating the event emails every active member, asking for their response.", "Create and send 2 requests",
          "Creating the event asks every active member for their response, and the event shows on their To do. Nobody gets an email.", "Create and request without email"
      end
    end

    context "when signed in as a member who cannot create events" do
      it "refuses the form rather than offering one the submission would reject" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get new_group_event_path(member.group)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "GET /groups/:group_id/events/:id/duplicate" do
    # `duplicate` renders the `new` form, and `new` resolves new? through create?, so a rule that
    # let a paused member through here contradicted the one guarding the other door onto it.
    context "when signed in as a paused member" do
      it "refuses, exactly as new does" do
        event = create(:event)
        actor = create(:member, :paused, group: event.group)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(response).to redirect_to root_path
      end
    end

    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        get duplicate_group_event_path(event.group, event)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        event = create(:event)
        sign_in_as(create(:user))

        get duplicate_group_event_path(event.group, event)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as the event's manager" do
      it "cannot duplicate the event, which is creating one" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as an events administrator" do
      it "says which event it copied and what the copy changed" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, starts_at: Time.zone.local(2026, 9, 2, 19), ends_at: Time.zone.local(2026, 9, 2, 21))
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(response.body).to include "Duplicate event", "Copied from Wed 2 Sep. Dates moved on 7 days, status back to unconfirmed, nobody registered yet."
        expect(response.body).to include %(value="2026-09-09T19:00:00"), "Create copy</button>"
        expect(Nokogiri::HTML(response.body).at_css("input[name=original_id]")["value"]).to eq event.id.to_s
      end

      # `dup` copies the `address_id` but not the loaded address, so the form reading it on the copy was a lazy load the strict loading refuses.
      it "copies an event that has an address, with the address" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, address: create(:address, name: "KBBL Broadcasting"))
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(response).to have_http_status :ok
        expect(response.body).to include "KBBL Broadcasting"
      end

      # The app's alert kinds and nothing custom: the copy's note is an info alert, announced politely since it describes the form rather than reporting a failure.
      it "picks reserving a spot for every active member, since the copy is a new event" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).at_css("input[name='event[list_filling]'][checked]")["value"]).to eq "reserve"
      end

      # WHY: GHI-613 AC2. The copied event's list carries over to nobody, so the sheet counts every active member.
      it "draws the request's confirm sheet, counting every active member whoever is on the copied event's list" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        create(:registration, event:, member: create(:member, :active, group: actor.group), answer: :unanswered)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(page_text(Nokogiri::HTML(response.body).at_css("dialog").to_html)).to include "Ask 3 members for a response?", "Create and send 3 requests"
      end

      # WHY: GHI-647 AC5. The copy opens the same form, so its sheet carries the same switch, posting with the copy's form.
      it "puts the Ask them by email switch, on, in the copy's request sheet" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        html = Nokogiri::HTML(response.body)
        switch = html.at_css("dialog input[type=checkbox][role=switch][name=email][value='1'][checked]")
        expect(html.at_css("form##{switch["form"]} input[name=original_id]")["value"]).to eq event.id.to_s
      end

      it "states what the copy changed in an info alert" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).at_css("[role=status].alert-info")&.text).to include "Copied from"
      end

      # `Event#duplicate` is `dup`, so the copy carries the original's `creator_id`. Nothing submits
      # it, which is what makes the duplicate belong to whoever saves it rather than to whoever made
      # the original.
      it "carries no creator into the form" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get duplicate_group_event_path(event.group, event)

        expect(response.body).not_to include "event[creator_id]"
      end
    end
  end

  describe "GET /groups/:group_id/events/:id/edit" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        get edit_group_event_path(event.group, event)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        event = create(:event)
        sign_in_as(create(:user))

        get edit_group_event_path(event.group, event)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an events administrator" do
      it "shows the edit event page" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response).to have_http_status :ok
      end

      # WHY: a saved event's form requests nothing, so its save must not stand behind the new event form's request sheet.
      it "draws no request confirm sheet" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(page_text(response.body)).to include "Delete this event?"
        expect(response.body).not_to include "for a response?"
      end

      it "leads the form's button row with Delete, opening the plain confirm sheet" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        trigger = Nokogiri::HTML(response.body).at_css("form[action='#{group_event_path(event.group, event)}'] .btn:first-child[type='submit']")
        expect([ trigger["form"], trigger.text.strip ]).to eq [ "#{ActionView::RecordIdentifier.dom_id(event, :confirm_delete)}_form", "Delete event" ]
        expect(response.body).to include "Delete this event?", "Keep event"
        expect(response.body).not_to include "to confirm"
      end

      # The trash, the cross and the check, read off each icon's own drawing, since the legend names the meaning and the file names the glyph.
      it "draws an icon in every button of the form's row" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        row = Nokogiri::HTML(response.body).at_css("form[action='#{group_event_path(event.group, event)}'] .btn[form]").parent
        drawing = ->(name) { File.read(Rails.root.join("app/assets/svg/icons/heroicons/mini/#{name}.svg"))[/ d="([^"]+)"/, 1] }
        expect(row.css(".btn").map { [ it.text.strip, it.at_css("svg.size-icon-control path")["d"] ] }).to eq [
          [ "Delete event", drawing.("trash") ], [ "Cancel", drawing.("x-mark") ], [ "Save changes", drawing.("check") ]
        ]
      end

      # `Group#addresses` offers the group's home address beside the events' own, and correcting it
      # is the owner's alone, so the row is offered for use but not for correction.
      it "offers the pencil on an event's address and not on the group's home address" do
        home  = create(:address, name: "Rehearsal Hall")
        actor = create(:member, :active, :events_administrator, group: create(:group, address: home))
        venue = create(:address, name: "Studio B")
        event = create(:event, group: actor.group, address: venue)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response.body).to include "Rehearsal Hall"
        expect(Nokogiri::HTML(response.body).css("a[aria-label='Edit place']").map { [ it["href"], it.text.strip ] }).to eq [ [ edit_address_path(venue), "" ] ]
      end

      # The saved address drawn into the new-address fields would be built afresh by every plain
      # Save, so the fields are drawn empty and the saved address is picked instead.
      it "picks the saved address and leaves the new-address fields empty" do
        actor = create(:member, :active, :events_administrator)
        venue = create(:address, name: "Studio B")
        event = create(:event, group: actor.group, address: venue)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response.body).to include %(value="#{venue.id}" checked="checked")
        expect(response.body).not_to include %(value="Studio B")
      end
    end

    context "when signed in as an events administrator, editing who is on the list" do
      it "puts a trash on each member on the list and a + on each active member off it" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        listed = create(:registration, event:, member: create(:member, :active, group: event.group)).member
        missing = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        fragment = Nokogiri::HTML(response.body)
        expect(fragment.at_css("input[name='removing_ids[]'][value='#{listed.id}']")["disabled"]).to be_nil
        expect(fragment.at_css("input[name='adding_ids[]'][value='#{missing.id}']")).to be_present
      end

      it "folds who is on the list shut on the edit page" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).at_css("#event_list details")["open"]).to be_nil
      end

      it "puts a disabled add on a paused member off the list" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        paused = create(:member, :paused, group: event.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).at_css("input[name='adding_ids[]'][value='#{paused.id}']")["disabled"]).to eq "disabled"
      end

      # A paused or inactive member's registration has no other way off the list.
      it "puts a trash on a paused and an inactive member's registration, and lists no inactive member off the list" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        paused = create(:registration, event:, member: create(:member, :paused, group: event.group)).member
        gone = create(:registration, event:, member: create(:member, :inactive, group: event.group)).member
        unlisted = create(:member, :inactive, group: event.group, user: create(:user, first_name: "Dora"))
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).css("input[name='removing_ids[]']").map { it["value"] }).to contain_exactly paused.id.to_s, gone.id.to_s
        expect(page_text(response.body)).not_to include unlisted.full_name
      end

      # WHY: #511 AC1, literal names, because the XPath below quotes each one and a Faker name carrying an apostrophe would end the literal early.
      it "badges a member on the list who is not active with their status, beside the name, and an active one with nothing" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        alice = create(:registration, event:, member: create(:member, :active, group: event.group, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))).member
        ben = create(:registration, event:, member: create(:member, :paused, group: event.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))).member
        carla = create(:registration, event:, member: create(:member, :inactive, group: event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))).member
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        badges = [ alice, ben, carla ].map { |member| Nokogiri::HTML(response.body).xpath("//div[span[normalize-space()='#{member.full_name}']]/span[contains(@class, 'badge')]").map(&:text) }
        expect(badges).to eq [ [], [ "paused" ], [ "inactive" ] ]
      end
    end

    context "when signed in as the event's manager" do
      it "shows the edit event page, holding no role at all" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response).to have_http_status :ok
      end

      it "offers no Delete, which is not the manager's to do" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response.body).to include "Save changes</button>"
        expect(response.body).not_to include "Delete event"
      end

      # WHY: GHI-530 AC2. The edit form's list offers the manager the trash on every row.
      it "puts the trash on a member on the list enabled" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        listed = create(:registration, event:, member: create(:member, :active, group: event.group)).member
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(Nokogiri::HTML(response.body).at_css("input[name='removing_ids[]'][value='#{listed.id}']")["disabled"]).to be_nil
      end

      # The order the fields are filled in is a decision of the owner's, and only the markup's order says it.
      it "draws who is on the list after the dates, and Where between the manager and the description" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        fields = %w[ event_ends_at event_list event_manager_id event_address_id_ event_description ]
        expect(fields.map { response.body.index(%(id="#{it}")) }).to eq fields.map { response.body.index(%(id="#{it}")) }.sort
      end
    end

    context "when signed in as an administrator" do
      it "ends with Delete" do
        actor = create(:member, :active, :administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response.body).to include "Delete this event?"
      end
    end

    # Opening the form is a write rule, so a paused member is refused a form whose Save they could
    # not use, whatever roles they hold.
    context "when signed in as a paused events administrator" do
      it "refuses the form" do
        actor = create(:member, :paused, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_event_path(event.group, event)

        expect(response).to redirect_to root_path
      end
    end

    # Creating an event is a record of who made it and confers nothing afterwards: the role that
    # allowed it may be gone tomorrow while the column stays.
    context "when signed in as the event's creator, holding no role" do
      it "refuses the form" do
        event = create(:event)
        sign_in_as(event.creator.user)

        get edit_group_event_path(event.group, event)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /groups/:group_id/events" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        group = create(:group)

        post group_events_path(group), params: { event: { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and does not create the event" do
        group  = create(:group)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour }
        sign_in_as(create(:user))

        expect { post group_events_path(group), params: { event: params } }
          .not_to change(Event, :count)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an events administrator" do
      # The creator assertion belongs here rather than only in the model spec: the default reads
      # `Current.member`, which needs both the session resumed and `GroupScoped` having assigned
      # `Current.group`, and only a real request proves the two happen before the create runs. A
      # reordering that left either unset would pass every model spec.
      it "creates the event with the signed-in member as its creator" do
        creator = create(:member, :active, :events_administrator)
        sign_in_as(creator.user)
        params  = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour }

        expect { post group_events_path(creator.group), params: { event: params } }.to change(Event, :count).by(1)
        expect(response).to redirect_to group_event_path(creator.group, Event.sole)
        expect(Event.sole.creator).to eq creator
      end

      it "re-renders the new page with the address fields when the event is invalid" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)

        expect { post group_events_path(member.group), params: { event: { name: "" } } }
          .not_to change(Event, :count)

        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include "event_address_attributes_name"
      end

      it "keeps a typed address in the re-rendered new page when the event is invalid" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)

        post group_events_path(member.group), params: { event: { name: "", address_attributes: { name: "Rehearsal room" } } }

        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include %(value="Rehearsal room")
      end

      it "keeps every typed value, and the message under the field it is about" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)
        params = { name: "", status: "confirmed", category: "gig", description: "Bring the scores", manager_id: member.id,
                   starts_at: "2026-10-01T19:00", ends_at: "2026-10-01T21:00" }

        post group_events_path(member.group), params: { event: params }

        fragment = Nokogiri::HTML(response.body)
        expect(fragment.at_css("p#event_name_error").text).to eq "Name can't be blank"
        expect(fragment.css("input[type=radio][checked]").map { it["value"] }).to include "confirmed", "gig"
        expect(fragment.at_css("textarea#event_description").text.strip).to eq "Bring the scores"
        expect(fragment.at_css("select#event_manager_id option[selected]")["value"]).to eq member.id.to_s
      end

      it "re-renders the new event screen when a new event is refused" do
        member = create(:member, :active, :events_administrator)
        sign_in_as(member.user)

        post group_events_path(member.group), params: { event: { name: "" } }

        fragment = Nokogiri::HTML(response.body)
        expect(headings(response.body)).to include "New event"
        expect(response.body).to include "Create event</button>"
        expect(fragment.at_xpath("//a[normalize-space()='Cancel']")["href"]).to eq group_events_path(member.group)
        expect(page_text(response.body)).not_to include "Copied from"
      end

      it "re-renders the duplicate screen when a copy is refused" do
        member   = create(:member, :active, :events_administrator)
        original = create(:event, group: member.group, starts_at: Time.zone.local(2026, 9, 2, 19), ends_at: Time.zone.local(2026, 9, 2, 21))
        sign_in_as(member.user)

        post group_events_path(member.group), params: { original_id: original.id, event: { name: "" } }

        fragment = Nokogiri::HTML(response.body)
        expect(headings(response.body)).to include "Duplicate event"
        expect(page_text(response.body)).to include "Copied from Wed 2 Sep."
        expect(response.body).to include "Create copy</button>"
        expect(fragment.at_xpath("//a[normalize-space()='Cancel']")["href"]).to eq group_event_path(member.group, original)
      end

      it "keeps every typed value of a refused copy, the message under its field and the summary" do
        member   = create(:member, :active, :events_administrator)
        original = create(:event, group: member.group)
        sign_in_as(member.user)

        post group_events_path(member.group), params: { original_id: original.id, event: { name: "", description: "Bring the scores" } }

        fragment = Nokogiri::HTML(response.body)
        expect(fragment.at_css("textarea#event_description").text.strip).to eq "Bring the scores"
        expect(fragment.at_css("p#event_name_error").text).to eq "Name can't be blank"
        expect(fragment.at_css("#error_explanation[role=alert]")).to be_present
      end

      it "carries the original again, so a second refused copy is still the duplicate screen" do
        member   = create(:member, :active, :events_administrator)
        original = create(:event, group: member.group)
        sign_in_as(member.user)

        post group_events_path(member.group), params: { original_id: original.id, event: { name: "" } }

        expect(Nokogiri::HTML(response.body).at_css("input[name=original_id]")["value"]).to eq original.id.to_s
      end

      it "re-renders the new event screen for an original that belongs to another group" do
        member  = create(:member, :active, :events_administrator)
        foreign = create(:event, starts_at: Time.zone.local(2026, 8, 19, 19), ends_at: Time.zone.local(2026, 8, 19, 21))
        sign_in_as(member.user)

        post group_events_path(member.group), params: { original_id: foreign.id, event: { name: "" } }

        expect(headings(response.body)).to include "New event"
        expect(page_text(response.body)).not_to include "Copied from", "Wed 19 Aug"
      end

      it "creates no event for a member who manages one but holds no role" do
        actor = create(:member, :active)
        create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour }

        expect { post group_events_path(actor.group), params: { event: params } }
          .not_to change(Event, :count)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as an events administrator filling the list" do
      it "reserves a place for every active member, requests nothing, and leaves out a paused one" do
        creator = create(:member, :active, :events_administrator)
        active = create(:member, :active, group: creator.group)
        create(:member, :paused, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "reserve" }

        post group_events_path(creator.group), params: { event: params }

        expect(Event.sole.registrations.where(answer_requested_at: nil).pluck(:member_id)).to contain_exactly(creator.id, active.id)
      end

      it "requests a response from every active member, and leaves out a paused one" do
        creator = create(:member, :active, :events_administrator)
        active = create(:member, :active, group: creator.group)
        create(:member, :paused, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }

        post group_events_path(creator.group), params: { event: params }

        expect(Event.sole.registrations.where.not(answer_requested_at: nil).pluck(:member_id)).to contain_exactly(creator.id, active.id)
      end

      # WHY: GHI-602 AC1.
      it "names the member who saved the form, not the event's manager, in every email requesting a response" do
        creator = create(:member, :active, :events_administrator, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
        manager = create(:member, :active, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, manager_id: manager.id, list_filling: "request" }

        expect { post group_events_path(creator.group), params: { event: params, email: "1" } }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ instance_of(Registration) ]).exactly(2).times
      end

      it "fills nothing when Not now stays picked" do
        creator = create(:member, :active, :events_administrator)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "" }

        post group_events_path(creator.group), params: { event: params }

        expect(Event.sole.registrations).to be_empty
      end

      # WHY: GHI-647 AC3. The same active members are asked as with email, the paused one left out, and nobody is emailed.
      it "requests a response from every active member and emails nobody with the switch off" do
        creator = create(:member, :active, :events_administrator)
        active = create(:member, :active, group: creator.group)
        create(:member, :paused, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }

        expect { post group_events_path(creator.group), params: { event: params } }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
        expect(Event.sole.registrations.where.not(answer_requested_at: nil).pluck(:member_id)).to contain_exactly(creator.id, active.id)
      end

      # WHY: GHI-647 AC4. The new event's page carries the alert #642 added, so the manager can share the To do link in the group's own chat.
      it "lands on an info alert offering the To do link after creating with the switch off" do
        creator = create(:member, :active, :events_administrator)
        create(:member, :active, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }

        post group_events_path(creator.group), params: { event: params }
        follow_redirect!

        alert = Nokogiri::HTML(response.body).at_css("#to_do")
        expect(alert.text.squish).to include "2 responses requested. Nobody was emailed, so share the To do link instead.", "Copy the To do link"
        expect(alert.at_css("[data-clipboard-content-value]")["data-clipboard-content-value"]).to eq "http://www.example.com/groups/#{creator.group.id}/events?scope=to_do"
      end

      # WHY: GHI-647 AC5. A copy posts the same form, its source named beside it.
      it "requests a response from every active member and emails nobody when a copy is created with the switch off" do
        creator = create(:member, :active, :events_administrator)
        original = create(:event, group: creator.group, creator:, manager: creator)
        active = create(:member, :active, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }

        expect { post group_events_path(creator.group), params: { original_id: original.id, event: params } }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
        expect(creator.group.events.where.not(id: original.id).sole.registrations.where.not(answer_requested_at: nil).pluck(:member_id)).to contain_exactly(creator.id, active.id)
      end

      # WHY: PR #660's RF2. A canceled event is open to no answers, so a request without email asks nobody, and the save says it created the event rather than that nobody was left.
      it "lands on the created notice when a canceled event is created with the request picked and the switch off" do
        creator = create(:member, :active, :events_administrator)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", status: "canceled", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }

        post group_events_path(creator.group), params: { event: params }

        expect(Event.sole).to be_canceled
        expect(flash[:notice]).to eq "Event was successfully created."
      end

      # WHY: PR #660's RF1. A reserve save posts no email either, and asks nobody, so it keeps the created notice rather than the To do alert.
      it "lands on the created notice when Reserve is the pick and the switch is off" do
        creator = create(:member, :active, :events_administrator)
        create(:member, :active, group: creator.group)
        sign_in_as(creator.user)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "reserve" }

        post group_events_path(creator.group), params: { event: params }

        expect(flash[:notice]).to eq "Event was successfully created."
        expect(flash[:to_do]).to be_nil
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and does not create the event" do
        member = create(:member, :paused)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour }
        sign_in_as(member.user)

        expect { post group_events_path(member.group), params: { event: params } }
          .not_to change(Event, :count)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a member holding no role" do
      it "emails nobody when the refused form asked to request responses" do
        member = create(:member, :active)
        create(:member, :active, group: member.group)
        params = { name: "Rehearsal", starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour, list_filling: "request" }
        sign_in_as(member.user)

        expect { post group_events_path(member.group), params: { event: params } }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      end
    end
  end

  describe "PATCH /groups/:group_id/events/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and leaves the event unchanged" do
        event = create(:event, name: "Original")
        sign_in_as(create(:user))

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" } }

        expect(response).to have_http_status :not_found
        expect(event.reload.name).to eq "Original"
      end
    end

    context "when signed in as an events administrator" do
      it "updates the event" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" } }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(event.reload.name).to eq "Renamed"
      end

      it "re-renders the edit page with the address fields when the event is invalid" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "" } }

        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include "event_address_attributes_name"
      end

      it "keeps the event's address on the re-rendered edit page when the event is invalid" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, address: create(:address))
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "" } }

        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include edit_address_path(event.address)
      end

      it "reserves a place for each member added and removes each member taken off, saving the event with them" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        leaving = create(:registration, event:, member: create(:member, :active, group: event.group))
        arriving = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, adding_ids: [ arriving.id ], removing_ids: [ leaving.member_id ] }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(event.reload.name).to eq "Renamed"
        expect(event.registrations.pluck(:member_id, :answer)).to contain_exactly [ arriving.id, "unanswered" ]
      end

      it "changes nobody on the list when the event is invalid, and keeps the member added marked" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        arriving = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        expect { patch group_event_path(event.group, event), params: { event: { name: "" }, adding_ids: [ arriving.id ] } }
          .not_to change(Registration, :count)
        expect(response).to have_http_status :unprocessable_content
        expect(Nokogiri::HTML(response.body).at_css("input[name='adding_ids[]'][value='#{arriving.id}']")["checked"]).to eq "checked"
      end

      it "draws who is on the list open when a refused save keeps rows marked" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        arriving = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "" }, adding_ids: [ arriving.id ] }

        expect(Nokogiri::HTML(response.body).at_css("#event_list details")["open"]).to eq "open"
      end

      it "ignores a posted group_id, leaving the event in its own group" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        other_group = create(:group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { group_id: other_group.id } }

        expect(event.reload.group).to eq actor.group
      end
    end

    context "when signed in as an events administrator, with a list that moved or a forged post" do
      it "leaves another event's registration alone, whatever is posted for removal" do
        event = create(:event)
        elsewhere = create(:registration, event: create(:event, group: event.group), member: create(:member, :active, group: event.group))
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, removing_ids: [ elsewhere.member_id ] }

        expect(Registration.exists?(elsewhere.id)).to be true
      end

      # One member a post, so each guard in `arriving_members` is what refuses its own case.
      it "refuses the save, adding nobody, when a member marked to add is paused, inactive, already on the list or from another group" do
        event = create(:event, name: "Original")
        registered = create(:registration, event:, member: create(:member, :active, group: event.group)).member
        unoffered = [ create(:member, :paused, group: event.group), create(:member, :inactive, group: event.group), registered, create(:member, :active) ]
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        statuses = unoffered.map { |member| patch(group_event_path(event.group, event), params: { event: { name: "Renamed" }, adding_ids: [ member.id ] }) }

        expect(statuses).to all eq 422
        expect([ Registration.count, event.reload.name ]).to eq [ 1, "Original" ]
      end

      it "draws the form again after that refusal, with the typed values and the other marks kept and the paused member's add disabled" do
        event = create(:event, name: "Original")
        arriving, paused = create_list(:member, 2, :active, group: event.group)
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)
        paused.update!(status: :paused)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, adding_ids: [ arriving.id, paused.id ] }

        form = Nokogiri::HTML(response.body)
        expect([ flash[:alert], form.at_css("input[name='event[name]']")["value"] ]).to eq [ EventsController::MOVED_ON, "Renamed" ]
        expect([ arriving, paused ].map { |member| form.at_css("input[name='adding_ids[]'][value='#{member.id}']").to_h.slice("checked", "disabled") }).to eq [ { "checked" => "checked" }, { "disabled" => "disabled" } ]
      end

      # The row the intersection cannot see: it lands after `arriving_members` has read the set and reaches the unique index instead. The racing row rolls back with the rest here, where a real one on another connection would not, so what this proves is the answer rather than the row count.
      it "draws the form again, saving nothing, when somebody is added to the list mid-request" do
        event = create(:event, name: "Original")
        available = create(:member, :active, group: event.group)
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        racing_on(event) do
          patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, adding_ids: [ available.id ] }
        end

        expect(response).to have_http_status :unprocessable_content
        expect(flash[:alert]).to include "somebody changed the list"
        expect(event.reload.name).to eq "Original"
      end
    end

    context "when signed in as the event's manager editing who is on the list" do
      it "checks the registering row before reserving" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        arriving = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        expect { patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, adding_ids: [ arriving.id ] } }
          .to be_authorized_to(:create?, have_attributes(event_id: event.id)).with(RegistrationPolicy)
      end

      # The rule is checked against the event as it was loaded, so handing it on in the same save
      # does not take the manager's own reserving away from them.
      it "still reserves when the same save hands the event to somebody else" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        successor = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { manager_id: successor.id }, adding_ids: [ successor.id ] }

        expect(event.reload.manager).to eq successor
        expect(event.registrations.pluck(:member_id)).to eq [ successor.id ]
      end

      # The form drawn again after a refused save asks the same question the save did, of the event as it was loaded, so the manager's marks survive a hand-on typed in the same go.
      it "keeps the member added marked when a save that hands the event on is refused" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        successor = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "", manager_id: successor.id }, adding_ids: [ successor.id ] }

        expect(response).to have_http_status :unprocessable_content
        expect(Nokogiri::HTML(response.body).at_css("input[name='adding_ids[]'][value='#{successor.id}']")&.[]("checked")).to eq "checked"
      end

      # WHY: GHI-530 AC2. A removal the manager posts lands, so the registration leaves the roster and the list alike.
      it "removes another member's registration" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        listed = create(:registration, event:, member: create(:member, :active, group: event.group))
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, removing_ids: [ listed.member_id ] }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(event.registrations.where(id: listed.id)).not_to exist
      end

      # WHY: GHI-530 AC2. Their own registration included.
      it "removes their own registration" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        own = create(:registration, event:, member: actor)
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" }, removing_ids: [ actor.id ] }

        expect(event.registrations.where(id: own.id)).not_to exist
      end

      # The trash asks nothing of the event, so the form drawn again after a refused save keeps the manager's removal mark enabled even when the event already carries the posted successor, and it posts again on the next Save.
      it "keeps the member removed marked and enabled when a save that hands the event on is refused" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        successor = create(:member, :active, group: event.group)
        listed = create(:registration, event:, member: create(:member, :active, group: event.group)).member
        sign_in_as(actor.user)

        patch group_event_path(event.group, event), params: { event: { name: "", manager_id: successor.id }, removing_ids: [ listed.id ] }

        expect(response).to have_http_status :unprocessable_content
        trash = Nokogiri::HTML(response.body).at_css("input[name='removing_ids[]'][value='#{listed.id}']")
        expect([ trash["checked"], trash["disabled"] ]).to eq [ "checked", nil ]
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and leaves the event unchanged" do
        event = create(:event, name: "Original")
        member = create(:member, :paused, group: event.group)
        sign_in_as(member.user)

        patch group_event_path(event.group, event), params: { event: { name: "Renamed" } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(event.reload.name).to eq "Original"
      end
    end
  end

  describe "DELETE /groups/:group_id/events/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        expect { delete group_event_path(event.group, event) }
          .not_to change(Event, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and does not destroy the event" do
        event = create(:event)
        sign_in_as(create(:user))

        expect { delete group_event_path(event.group, event) }
          .not_to change(Event, :count)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an events administrator" do
      it "destroys the event" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group)
        sign_in_as(actor.user)

        expect { delete group_event_path(event.group, event) }
          .to change(Event, :count).by(-1)

        expect(response).to redirect_to group_events_path(event.group)
      end
    end

    context "when signed in as the event's manager" do
      it "refuses, because filling an event is the manager's job and deleting one is not" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, manager: actor)
        sign_in_as(actor.user)

        expect { delete group_event_path(event.group, event) }
          .not_to change(Event, :count)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and does not destroy the event" do
        event = create(:event)
        member = create(:member, :paused, group: event.group)
        sign_in_as(member.user)

        expect { delete group_event_path(event.group, event) }
          .not_to change(Event, :count)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "foreign keys posted in the body" do
    # Pointing an event at another group's address is what makes it an owner of that address - and
    # so lets it be edited - by somebody with no claim on it. The picker is scoped; the parameter
    # was not.
    it "ignores an address_id belonging to another group" do
      event = create(:event, address: create(:address))
      actor = create(:member, :active, group: event.group)
      elsewhere = create(:address, name: "Someone Else's Venue")
      create(:group, address: elsewhere)
      sign_in_as(actor.user)

      patch group_event_path(event.group, event), params: { event: { address_id: elsewhere.id } }

      expect(event.reload.address).not_to eq elsewhere
    end

    # A member of the event's own group, holding the role that carries the update through, and a
    # name posted alongside so the update is one that lands: the new name proves the request was
    # processed and the unchanged creator proves the parameter is gone rather than guarded. An
    # outsider's id would prove neither, since the guard that used to drop it and the parameter's
    # absence are indistinguishable from out there.
    it "ignores a creator_id, even one from the event's own group" do
      actor = create(:member, :active, :events_administrator)
      event = create(:event, group: actor.group)
      sign_in_as(actor.user)

      patch group_event_path(event.group, event), params: { event: { name: "Renamed", creator_id: actor.id } }

      expect(event.reload.name).to eq "Renamed"
      expect(event.creator).not_to eq actor
    end

    # The second door onto an address, and the one the policy cannot see. `address_attributes` with
    # an `:id` would have `accepts_nested_attributes_for` update that address in place with only
    # `EventPolicy#update?` checked, so an events_administrator edited the group's home address that
    # `AddressPolicy` reserves to the `owner`. With no `:id` permitted the attributes build a new
    # address and the event is repointed at it, which is this actor's own to do - what they cannot
    # do is reach the address they named. Both halves are asserted: an untouched home address alone
    # would pass just as well if the whole update had failed, and the new name proves it did not.
    it "builds a new address rather than editing the one address_attributes names" do
      home  = create(:address, name: "Rehearsal Hall")
      group = create(:group, address: home)
      event = create(:event, group:, address: home)
      actor = create(:member, :active, :events_administrator, group:)
      sign_in_as(actor.user)

      patch group_event_path(group, event),
        params: { event: { name: "Renamed", address_attributes: { id: home.id, name: "Hijacked" } } }

      expect(event.reload.name).to eq "Renamed"
      expect(home.reload.name).to eq "Rehearsal Hall"
      expect(event.address.name).to eq "Hijacked"
    end

    # The form draws the new-address fields whichever row is picked, so a reader who typed into
    # them and then picked a saved address posts both. The pick is what they chose last.
    it "uses a picked address and builds nothing from new-address fields posted beside it" do
      actor = create(:member, :active, :events_administrator)
      event = create(:event, group: actor.group)
      venue = create(:address, name: "Studio B")
      create(:event, group: actor.group, address: venue)
      sign_in_as(actor.user)

      expect {
        patch group_event_path(event.group, event), params: { event: { address_id: venue.id, address_attributes: { name: "Typed first" } } }
      }.not_to change(Address, :count)

      expect(event.reload.address).to eq venue
    end

    it "builds the new address when the New address row is picked" do
      actor = create(:member, :active, :events_administrator)
      event = create(:event, group: actor.group, address: create(:address, name: "Studio B"))
      sign_in_as(actor.user)

      patch group_event_path(event.group, event), params: { event: { address_id: "", address_attributes: { name: "Village Hall" } } }

      expect(event.reload.address.name).to eq "Village Hall"
    end
  end

  describe "an inactive member's event list" do
    it "does not include the former group's events" do
      event = create(:event, name: "Rehearsal")
      actor = create(:member, :inactive, group: event.group)
      sign_in_as(actor.user)

      get group_events_path(event.group)

      expect(response).to have_http_status :not_found
    end
  end

  describe "the To do reminder" do
    # WHY: GHI-556 AC4. Only the group's home screen reminds.
    it "is not shown on the event screen" do
      member = create(:member, :active)
      event = confirmed_event(member, days: 3, name: "Advent concert")
      create(:registration, member:, event:, answer: :unanswered)
      sign_in_as(member.user)

      get group_event_path(member.group, event)

      expect([ response.body.include?("Advent concert"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
    end

    # WHY: GHI-556 AC4. Only the group's home screen reminds.
    it "is not shown on the Upcoming list" do
      member = create(:member, :active)
      create(:registration, member:, event: confirmed_event(member, days: 3, name: "Advent concert"), answer: :unanswered)
      sign_in_as(member.user)

      get group_events_path(member.group)

      expect([ response.body.include?("Advent concert"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
    end

    # WHY: GHI-556 AC4.
    it "is not shown on To do" do
      member = create(:member, :active)
      create(:registration, member:, event: confirmed_event(member, days: 3, name: "Advent concert"), answer: :unanswered)
      sign_in_as(member.user)

      get group_events_path(member.group, scope: "to_do")

      expect([ response.body.include?("Advent concert"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
    end

    # WHY: GHI-556 AC4. A filter on keeps the reader on To do, so the reminder stays away there too.
    it "is not shown on To do with a filter on" do
      member = create(:member, :active)
      create(:registration, member:, event: confirmed_event(member, days: 3, name: "Advent concert", category: :gig), answer: :unanswered)
      sign_in_as(member.user)

      get group_events_path(member.group, scope: "to_do", category: %w[ gig ])

      expect([ response.body.include?("Advent concert"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
    end
  end

  # WHY: GHI-610 AC1. Each action preloads only what its response reads, which strict loading cannot prove, since it complains about a missing preload and never an unused one. Each example counts the preloads that touch the found event, so one association coming back changes a count even where the page preloads the same table for something else.
  describe "the preloads of the event an action finds" do
    let(:actor) { create(:member, :active, :events_administrator) }
    let(:event) { create(:event, group: actor.group, manager: create(:member, :active, group: actor.group), address: create(:address, :with_all_attributes)) }
    let(:listed) { create(:member, :active, group: actor.group) }

    before do
      create(:registration, event:, member: listed)
      sign_in_as(actor.user)
    end

    # The preloads that touch the found event, by name, each with how many times it was sent.
    def touching_the_event(preloads)
      people = [ event.creator, event.manager ]
      names = {
        "addresses.id=#{event.address_id}" => :place,
        "registrations.event_id=#{event.id}" => :list,
        "members.id=#{event.creator_id}" => :creator,
        "members.id=#{event.manager_id}" => :manager,
        "members.id=#{people.map(&:id).sort.join(",")}" => :both,
        "users.id=#{people.map(&:user_id).sort.join(",")}" => :their_users,
        "user_profiles.user_id=#{people.map(&:user_id).sort.join(",")}" => :their_profiles,
        "users.id=#{event.creator.user_id}" => :creator_user,
        "user_profiles.user_id=#{event.creator.user_id}" => :creator_profile,
        "users.id=#{event.manager.user_id}" => :manager_user,
        "user_profiles.user_id=#{event.manager.user_id}" => :manager_profile,
        "members.id=#{listed.id}" => :listed_member
      }
      preloads.filter_map { names[it] }.tally
    end

    # WHY: GHI-610 AC1.
    it "preloads the place, the list and both names on show, beside the roster's own read of the listed member" do
      expect(touching_the_event(preloads_sent { get group_event_path(event.group, event) }))
        .to eq(place: 1, list: 1, both: 1, their_users: 1, their_profiles: 1, listed_member: 1)
    end

    # WHY: GHI-610 AC1.
    it "preloads the place and the manager alone on duplicate, which copies the place and asks the manager's status" do
      expect(touching_the_event(preloads_sent { get duplicate_group_event_path(event.group, event) })).to eq(place: 1, manager: 1)
    end

    # WHY: GHI-610 AC1.
    it "preloads the place alone on edit, beside the list fields' own read of the listed member" do
      expect(touching_the_event(preloads_sent { get edit_group_event_path(event.group, event) })).to eq(place: 1, listed_member: 1)
    end

    # WHY: GHI-610 AC1.
    it "preloads the place alone on a refused update, which draws the form again" do
      expect(touching_the_event(preloads_sent { patch group_event_path(event.group, event), params: { event: { name: "" } } })).to eq(place: 1, listed_member: 1)
    end

    # WHY: GHI-610 AC1. The place and the list are the event's own preload for its touch and cascade, so the finder adds nothing.
    it "preloads the place and the list alone on destroy, for its touch and cascade" do
      preloads = preloads_sent { delete group_event_path(event.group, event) }

      expect([ touching_the_event(preloads), Event.exists?(event.id) ]).to eq [ { place: 1, list: 1 }, false ]
    end
  end

  # Runs the block with the row the request is about to write already landing from inside the request, after `arriving_members` has read the set, which is the only place a spec can reach that window. The lambda is held in a local so `skip_callback` is handed the object `set_callback` was given.
  def racing_on(event)
    insert = ->(registration) {
      Registration.insert_all!([ { event_id: event.id, member_id: registration.member_id,
        answer: Registration.answers[:unanswered], created_at: Time.current, updated_at: Time.current } ])
    }

    Registration.set_callback(:create, :before, insert)
    yield
  ensure
    Registration.skip_callback(:create, :before, insert)
  end

  # The screen the frames draw: a named creator and manager, a place, notes, and a roster of three
  # named members, one coming, one never asked and one asked, so every row an example reads has a name to find it by. The
  # reader is registered too, with `reader_answer:`, and the date is fixed because the schedule
  # line is copy the examples read.
  def detailed_event(reader, reader_answer: :yes, requested_at: Time.zone.parse("2026-08-30 10:30"))
    group = reader.group
    alice = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Alice", last_name: "Bird"))
    ben = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    carla = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
    event = create(:event,
      group:,
      creator: alice,
      manager: ben,
      name: "Tuesday rehearsal",
      category: :rehearsal,
      status: :confirmed,
      description: "Bring the new folders.",
      address: create(:address, name: "Community Hall"),
      starts_at: Time.zone.parse("2026-09-02 19:00"),
      ends_at: Time.zone.parse("2026-09-02 21:00"))
    create(:registration, event:, member: alice, answer: :yes)
    create(:registration, event:, member: ben, answer: :unanswered)
    create(:registration, event:, member: carla, answer: :unanswered, answer_requested_at: requested_at)
    create(:registration, event:, member: reader, answer: reader_answer)
    event
  end

  # An event the reader is in the middle of: started, not yet ended.
  def running_event(member)
    create(:event, group: member.group, creator: member, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
  end

  # The examples above need an event with a fixed name, place and offset rather than the factory's random ones, and `status:` is named because the base factory leaves it at the model default, `unconfirmed`.
  def upcoming_days(member, days)
    days.map { create(:event, group: member.group, creator: member, name: "Day #{it}", status: :confirmed, starts_at: Time.utc(2030, 1, it, 18), ends_at: Time.utc(2030, 1, it, 19)) }
  end

  def row_names(node) = node.css("li.list-row div.min-w-0 > a").map(&:text)

  def cursor_of(link) = Rack::Utils.parse_query(URI(link[:href]).query)["after"]

  def confirmed_event(member, days:, name: "Autumn concert", category: :other)
    create(:event,
      group: member.group,
      creator: member,
      name: name,
      category: category,
      status: :confirmed,
      address: create(:address, name: "Community Hall"),
      starts_at: days.days.from_now,
      ends_at: days.days.from_now + 2.hours)
  end

  # The names of the filter sheet's Miscellaneous picks on an events list page, or nil where the sheet draws no such group.
  def miscellaneous_picks(body)
    Nokogiri::HTML(body).css("dialog fieldset").find { it.at_css("legend").text == "Miscellaneous" }&.css("input")&.map { it["aria-label"] }
  end

  # The Who's coming line under an event's row, told from the question that can share its wrapper by its words.
  def whos_coming_line(html, event)
    html.css("##{ActionView::RecordIdentifier.dom_id(event)} .list-col-wrap > p").find { it.text.squish.start_with?("Who’s coming?") }
  end

  # The event screen's Who's coming summary tags as each one's label and number, in the order it draws them.
  def summary_tags(body)
    Nokogiri::HTML(body).css("details.collapse > summary span").select { it.at_xpath("svg[@role='img']") }.map { [ it.at_css("svg")["aria-label"], it.text.strip ] }
  end

  # That line's tags as each one's label and number, in the order it draws them, or nil where the row draws no line.
  def whos_coming_tags(html, event)
    whos_coming_line(html, event)&.xpath(".//span[svg[@role='img']]")&.map { [ it.at_css("svg")["aria-label"], it.text.strip ] }
  end
end
