require 'rails_helper'

RSpec.describe "Groups", type: :request do
  describe "GET /groups" do
    # WHY: #472 AC1, `ProfileSetup` sending a user without a first name and a mobile to the profile form from every page, the groups list being the one signing in lands on.
    context "when signed in without a first name and a mobile" do
      it "sends them to the profile form, carrying the list to come back to" do
        sign_in_as(create(:user, :not_set_up))

        get groups_path

        expect(response).to redirect_to edit_user_profile_path(return_to: groups_path)
        expect(flash[:info]).to eq "Complete your profile to continue."
      end

      it "sends them when only the mobile is missing" do
        user = create(:user, :not_set_up)
        user.profile.update!(first_name: "Ada", last_name: "Lovelace")
        sign_in_as(user)

        get groups_path

        expect(response).to redirect_to edit_user_profile_path(return_to: groups_path)
      end
    end

    # WHY: #498, home being the group itself for a member of exactly one current group, counted the way the policies count membership.
    context "when signed in as a member of exactly one current group" do
      it "takes an active member from the root to the group's page, per AC1" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get root_path

        expect(response).to redirect_to group_path(member.group)
      end

      it "takes an active member from the groups list to the group's page, per AC1" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get groups_path

        expect(response).to redirect_to group_path(member.group)
      end

      it "takes a paused member to the group's page too, per AC1" do
        member = create(:member, :paused)
        sign_in_as(member.user)

        get root_path

        expect(response).to redirect_to group_path(member.group)
      end

      it "lands an active member who is invited elsewhere on the active group, per AC4" do
        member = create(:member, :active)
        create(:member, :invited, user: member.user)
        sign_in_as(member.user)

        get root_path

        expect(response).to redirect_to group_path(member.group)
      end

      it "lands an active member who has left another group on the active group, per AC4" do
        member = create(:member, :active)
        create(:member, :inactive, user: member.user)
        sign_in_as(member.user)

        get root_path

        expect(response).to redirect_to group_path(member.group)
      end
    end

    context "when signed in as a member of two current groups" do
      it "shows the groups list, per AC2" do
        member = create(:member, :active)
        create(:member, :paused, user: member.user)
        sign_in_as(member.user)

        get root_path

        expect(response).to have_http_status :ok
      end

      # WHY: GHI-556 N3. The group list belongs to no group, so it reminds of none.
      it "shows no To do reminder on the groups list" do
        member = create(:member, :active)
        create(:member, :paused, user: member.user)
        ask_for_a_response(member)
        sign_in_as(member.user)

        get root_path

        expect([ response.body.include?("Your groups"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
      end
    end

    context "when signed in with no current group" do
      it "shows the groups list to a user in no group, per AC3" do
        sign_in_as(create(:user))

        get root_path

        expect(response).to have_http_status :ok
      end

      it "shows the groups list to a user whose only membership is invited, per AC3" do
        member = create(:member, :invited)
        sign_in_as(member.user)

        get root_path

        expect(response).to have_http_status :ok
      end
    end

    context "when not signed in" do
      it "redirects to the sign-in page" do
        get groups_path

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end

      # WHY: the root is where sign-in lands anyway, so the commonest sign-in URL stays bare.
      it "redirects from the root to the sign-in page carrying no destination" do
        get root_path

        expect(response).to redirect_to new_session_path
      end
    end

    context "when successfully signed in" do
      it "shows the groups page" do
        sign_in_as(create(:user))

        get groups_path

        expect(response).to have_http_status :ok
      end

      it "heads the shell with the Chorifico brand on chorifico.com" do
        host! "chorifico.com"
        sign_in_as(create(:user))

        get groups_path

        expect(Nokogiri::HTML(response.body).at_css("header h1").text.squish).to eq "Chorifico"
      end

      it "heads the shell with the Groupifico brand on a domain that carries no brand" do
        sign_in_as(create(:user))

        get groups_path

        expect(Nokogiri::HTML(response.body).at_css("header h1").text.squish).to eq "Groupifico"
      end

      it "keeps its own title on a branded domain" do
        host! "chorifico.com"
        sign_in_as(create(:user))

        get groups_path

        expect(Nokogiri::HTML(response.body).at_css("title").text).to eq "Your groups"
      end

      # WHY: the member holds a second current group, as every member reading the list below does, since a member of exactly one is taken straight to it (#498).
      it "lists only the groups the acting user belongs to" do
        member = create(:member)
        other_group = create(:group) # the acting user does not belong to this one
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).to include(ActionView::RecordIdentifier.dom_id(member.group))
        expect(response.body).not_to include(ActionView::RecordIdentifier.dom_id(other_group))
      end
    end

    # What a card says about the reader's standing and about the group. Which reader sees what is
    # this layer's question throughout, per the duplication rule in `.agents/testing.md`;
    # `spec/system/groups_index_spec.rb` only asserts that the cards paint and lead anywhere.
    describe "a group's card" do
      it "tags the reader who owns the group" do
        member = create(:member, :owner)
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).to include ">owner<"
      end

      it "tags the reader whose membership is paused" do
        member = create(:member, :paused)
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).to include ">paused<"
      end

      # Owner and paused are separate facts, and a group with a second active owner lets the first
      # pause and hold both - `Member#group_keeps_an_active_owner` permits it. Neither example above
      # reaches the combination, and an `if`/`elsif` passes both of them while telling such a reader
      # only that they own the group.
      it "tags a paused owner with both" do
        group = create(:group)
        # Not what permits the paused owner below - the record is inserted paused, past a guard
        # declared `on: :update` - but what makes the state one a real group can be in.
        create(:member, :owner, group:)
        member = create(:member, :paused, :owner, group:)
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).to include ">owner<"
        expect(response.body).to include ">paused<"
      end

      # An administrator administers members, which is a capability rather than a standing, and the
      # card says what the reader is. Watched failing against a tag drawn from `can_manage?`.
      it "tags an administrator with neither" do
        member = create(:member, :administrator)
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).not_to include ">owner<"
        expect(response.body).not_to include ">paused<"
      end

      # The reader is named as the event's creator deliberately: the event factory's `creator` is a
      # member of the same group, so letting it build its own would add a third person to a count
      # this example is about.
      it "counts the group's people and names the day it next meets" do
        freeze_time do
          member = create(:member, group: create(:group))
          create(:member, group: member.group)
          create(:member, :inactive, group: member.group) # has left, so is not one of the people
          create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          create(:member, user: member.user)
          sign_in_as(member.user)

          get groups_path

          expect(response.body).to include "2 members · next: #{2.days.from_now.strftime('%a %-d %b')}"
        end
      end

      it "says nothing is scheduled for a group with no upcoming event" do
        member = create(:member)
        create(:member, user: member.user)
        sign_in_as(member.user)

        get groups_path

        expect(response.body).to include "1 member · nothing scheduled"
      end
    end
  end

  describe "GET /groups/:id" do
    # WHY: #472 AC1.
    context "when signed in as a member without a first name and a mobile" do
      it "sends them to the profile form, carrying the group's page to come back to" do
        member = create(:member, user: create(:user, :not_set_up))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response).to redirect_to edit_user_profile_path(return_to: group_path(member.group))
      end
    end

    context "when not signed in" do
      it "redirects to the sign-in page" do
        get group_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get group_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an active member" do
      it "shows the group page" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response).to have_http_status :ok
      end

      # WHY: #368; the header trims a long group name, and a member of one group has no other screen that draws it whole, so the header carries it in the `title`.
      it "carries the group's whole name in the header's title" do
        member = create(:member, :active, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir"))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("header h1")["title"]).to eq "The Extraordinarily Long Named Riverside Community Choir"
      end

      # WHY: #368; the next-up card clamps a long event name at two lines, so its link carries the whole name in the `title`.
      it "carries the next-up event's whole name in its link's title" do
        member = create(:member, :active)
        create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed, name: "The Extraordinarily Long Named Spring Rehearsal", starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css(".card-title a")["title"]).to eq "The Extraordinarily Long Named Spring Rehearsal"
      end

      it "carries the group's whole name in the switcher's title for a member of two groups" do
        member = create(:member, :active, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir"))
        create(:member, :active, user: member.user)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("header summary h1")["title"]).to eq "The Extraordinarily Long Named Riverside Community Choir"
      end
    end

    context "when signed in as a paused member" do
      it "shows the group page" do
        member = create(:member, :paused)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response).to have_http_status :ok
      end

      it "reads successfully and writes unsuccessfully for the same member" do
        member = create(:member, :paused, group: create(:group, name: "Original"))
        sign_in_as(member.user)

        get group_path(member.group)
        expect(response).to have_http_status :ok

        patch group_path(member.group), params: { group: { name: "Renamed" } }
        expect(response).to redirect_to root_path
        expect(member.group.reload.name).to eq "Original"
      end
    end

    context "when signed in as an inactive member" do
      it "returns 404, exactly like a non-member" do
        member = create(:member, :inactive)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an invited member" do
      it "returns 404, exactly like a non-member" do
        member = create(:member, :invited)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response).to have_http_status :not_found
      end

      it "returns 404 on the group's member list and events too" do
        member = create(:member, :invited)
        sign_in_as(member.user)

        get group_members_path(member.group)
        expect(response).to have_http_status :not_found

        get group_events_path(member.group)
        expect(response).to have_http_status :not_found
      end
    end

    # The home's two states, and which controls each offers whom. `spec/system/group_home_spec.rb`
    # asserts that they paint; none of that comes back here.
    describe "the group home" do
      it "leads with the next event" do
        member = create(:member, group: create(:group))
        event = create(:event, :rehearsal, group: member.group, name: "Tuesday rehearsal", status: :confirmed,
          starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Tuesday rehearsal"
        expect(response.body).to include "Next rehearsal"
      end

      # The home reads `Group#featured_event`, so an event already running takes
      # the card from a later one here exactly as it does on the events list. Without this example
      # that line reverts green: every other example on this screen builds its event days out, so
      # the two methods agree in all of them.
      it "gives the card to a running event rather than the next one" do
        freeze_time do
          member = create(:member, group: create(:group))
          confirmed_rehearsal_spanning(member, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
          confirmed_rehearsal_spanning(member, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
          sign_in_as(member.user)

          get group_path(member.group)

          expect(response.body).to include "Happening now · ends in about 1 hour"
          expect(response.body).not_to include "Next rehearsal ·"
        end
      end

      # The answer row is `events/_response`'s, and which of its states it draws is the card examples' question below. What belongs here is that this screen hands the partial the reader's own registration at all: without `@membership`, `registration_for` gets nil and a reader whose response is requested never sees the question.
      it "draws the question for the reader's own registration" do
        member = create(:member, group: create(:group))
        event = create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed,
          starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member:, status: :response_requested)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Are you coming?"
      end

      # WHY: what a wrong filter looks like from the reader's side: an unconfirmed event is not a commitment, so no hero card is drawn for it, and the empty slots stand where the cards would be. A model spec cannot show this - `#featured_event` answering the wrong record and the card being drawn anyway are the same thing there.
      it "draws no hero card for a group whose only upcoming event is unconfirmed" do
        owner = create(:member, :owner)
        create(:event, :rehearsal, group: owner.group, creator: owner, status: :unconfirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 1.hour)
        sign_in_as(owner.user)

        get group_path(owner.group)

        expect(card_ids).to be_empty
      end

      # WHY: the card states the distance to the event in words, so the examples that read it freeze the clock, or "in 2 days" would depend on how long the suite takes to reach this file.
      it "states the card's distance to the event and its status" do
        freeze_time do
          owner = create(:member, :owner)
          create(:event, :rehearsal, group: owner.group, creator: owner, name: "Tuesday rehearsal", status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          sign_in_as(owner.user)

          get group_path(owner.group)

          expect(response.body).to include "Next rehearsal · in 2 days", "Confirmed rehearsal"
        end
      end

      # WHY: Frame 4h's pencil, with Duplicate leading Edit as on the event screen, each leading to its own action.
      it "offers an events administrator Duplicate before Edit on the card" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, :rehearsal, group: actor.group, name: "Tuesday rehearsal", status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(actor.user)

        get group_path(actor.group)

        links = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} a[aria-label]").map { [ it["aria-label"], it["href"] ] }
        expect(links).to eq [ [ "Duplicate Tuesday rehearsal", duplicate_group_event_path(actor.group, event) ], [ "Edit Tuesday rehearsal", edit_group_event_path(actor.group, event) ] ]
      end

      # WHY: `duplicate` authorizes `create?`, which managing an event does not grant.
      it "offers the manager of the event Edit alone on the card" do
        actor = create(:member, :active)
        create(:event, :rehearsal, group: actor.group, manager: actor, name: "Ours", status: :confirmed, starts_at: 2.days.from_now)
        sign_in_as(actor.user)

        get group_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("[id^=next_up] a[aria-label]").map { it["aria-label"] }).to eq [ "Edit Ours" ]
      end

      # WHY: #473 AC4. The card opens its event through the name's link stretched over it, so a screen reader meets that one link by the event's name rather than the whole card read out as a link.
      it "links the card to its event through the event's name alone" do
        owner = create(:member, :owner)
        event = create(:event, :rehearsal, group: owner.group, name: "Tuesday rehearsal", status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(owner.user)

        get group_path(owner.group)

        card = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(event, :next_up)}")
        expect([ card.ancestors("a").size, card.css("a[href='#{group_event_path(owner.group, event)}']").map { it.text.squish } ]).to eq [ 0, [ "Tuesday rehearsal" ] ]
      end

      # WHY: #473 AC6. The whole address line is the one map link, so its icon sits inside it as the Who's coming line's tags sit inside the roster link.
      it "links the card's whole address line, its icon included, to the map in a new tab" do
        owner = create(:member, :owner)
        event = create(:event, :rehearsal, group: owner.group, status: :confirmed, address: create(:address, name: "Community Hall"), starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(owner.user)

        get group_path(owner.group)

        links = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} a[target='_blank']")
        expect(links.map { [ it.text.squish, it.css("svg").size ] }).to eq [ [ "Community Hall", 1 ] ]
      end

      # WHY: #473 AC2 and AC4. The whole line is one roster link, so a screen reader meets its tags inside that link rather than beside it.
      it "links the card's whole Who’s coming line, tags included, to the event with its roster open" do
        owner = create(:member, :owner)
        event = confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member: owner, status: :yes)
        sign_in_as(owner.user)

        get group_path(owner.group)

        links = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} a[href='#{group_event_path(owner.group, event, responses: "show")}']")
        expect(links.map { [ it.text.squish.start_with?("Who’s coming?"), it.css("[aria-label]").map { |tag| tag["aria-label"] } ] }).to eq [ [ true, [ "yes", "maybe", "no", "no reply", "reserved" ] ] ]
      end

      it "draws the answer and the counts for a plain member who has answered" do
        member = create(:member, :active, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Dean"))
        event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member:, status: :yes)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Are you coming?", "no reply"
      end

      # The pills themselves rather than the copy above them: three forms, one target, one value each, and the reader's own answer lit. Without this the header carried both the positive and the negative assertion, so a card with no pills under it read as correct.
      #
      # The lit pill is matched by the class and the label in one tag rather than by the class alone, which any of the three carrying it would satisfy - so inverting the condition that lights it lights the other two and this still reddens. It stops at `</button>` and claims nothing about what follows: `button_to` puts its CSRF token there, empty only because this environment has forgery protection off.
      it "draws the three pills as forms writing the reader's own registration" do
        member = create(:member, :active)
        event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        registration = create(:registration, event:, member:, status: :maybe)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include %(action="#{group_event_registration_path(member.group, event, registration)}")
        expect(response.body).to include %(name="_method" value="patch")
        expect(response.body).to include %(name="registration[status]" value="yes"), %(name="registration[status]" value="maybe"), %(name="registration[status]" value="no")
        expect(response.body).to match %r{btn-warning[^>]*>\s*<svg.*?</svg>\s*Maybe\s*</button>}m
      end

      it "leaves the pills out for a paused member, who may not write an answer" do
        freeze_time do
          member = create(:member, :paused)
          event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          registration = create(:registration, event:, member:, status: :response_requested)
          sign_in_as(member.user)

          get group_path(member.group)

          expect(response.body).to include "Next rehearsal · in 2 days"
          expect(response.body).not_to include "Are you coming?"
          expect(response.body).not_to include %(action="#{group_event_registration_path(member.group, event, registration)}")
        end
      end

      # WHY: GHI-538 AC4. A held place is asked on the card, but a paused member may not answer it.
      it "leaves the pills out for a paused member whose place is reserved" do
        freeze_time do
          member = create(:member, :paused)
          event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          registration = create(:registration, event:, member:, status: :reserved)
          sign_in_as(member.user)

          get group_path(member.group)

          expect(response.body).to include "Next rehearsal · in 2 days"
          expect(response.body).not_to include "Are you coming?"
          expect(response.body).not_to include %(action="#{group_event_registration_path(member.group, event, registration)}")
        end
      end

      # WHY: GHI-538 AC2. Every registration is still reserved, so nobody on the event has been asked.
      it "asks a member whose place is reserved while nobody has been asked" do
        member = create(:member, :active)
        event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        registration = create(:registration, event:, member:, status: :reserved)
        create(:registration, event:, member: create(:member, group: member.group), status: :reserved)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Are you coming?", %(action="#{group_event_registration_path(member.group, event, registration)}")
        expect(response.body).to include %(name="registration[status]" value="yes"), %(name="registration[status]" value="maybe"), %(name="registration[status]" value="no")
      end

      # WHY: GHI-538 AC2. Another member's response is requested, which leaves the member's own held place as it was.
      it "asks a member whose place is reserved while somebody else has been asked" do
        member = create(:member, :active)
        event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        registration = create(:registration, event:, member:, status: :reserved)
        create(:registration, event:, member: create(:member, group: member.group), status: :response_requested)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Are you coming?", %(action="#{group_event_registration_path(member.group, event, registration)}")
        expect(response.body).to include %(name="registration[status]" value="yes"), %(name="registration[status]" value="maybe"), %(name="registration[status]" value="no")
      end

      # Both halves of the no-response-requested state in one example, because they are one behaviour: the tags are absent and a sentence stands where they were. The negative alone was satisfied by a card that drew nothing there at all, which is what this state used to look like.
      it "says no response is requested while every registration is still reserved" do
        freeze_time do
          owner = create(:member, :owner)
          event = confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          create(:registration, event:, member: owner, status: :reserved)
          sign_in_as(owner.user)

          get group_path(owner.group)

          expect(response.body).to include "Next rehearsal · in 2 days", "No responses requested yet · 1 on the list"
          expect(response.body).not_to include "no reply"
        end
      end

      it "offers Request responses while every registration is still reserved" do
        owner = create(:member, :owner)
        event = confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member: owner, status: :reserved)
        sign_in_as(owner.user)

        get group_path(owner.group)

        expect(response.body).to include "Request responses", group_event_response_request_path(owner.group, event)
      end

      it "offers no Request responses once a response has been requested" do
        freeze_time do
          owner = create(:member, :owner)
          event = confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          create(:registration, event:, member: owner, status: :response_requested)
          create(:registration, event:, member: create(:member, group: owner.group), status: :reserved)
          sign_in_as(owner.user)

          get group_path(owner.group)

          expect(response.body).to include "Next rehearsal · in 2 days"
          expect(response.body).not_to include "Request responses"
        end
      end

      # "Every registration is reserved" holds of an empty list, which has nobody to request from.
      it "offers no Request responses while nobody is on the list" do
        freeze_time do
          owner = create(:member, :owner)
          confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          sign_in_as(owner.user)

          get group_path(owner.group)

          expect(response.body).to include "Next rehearsal · in 2 days"
          expect(response.body).not_to include "Request responses"
        end
      end

      # Requesting moves active members' held places only, so a paused member's place leaves the button nothing to do.
      it "offers no Request responses while the only place held is a paused member's" do
        freeze_time do
          owner = create(:member, :owner)
          event = confirmed_rehearsal_spanning(owner, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          create(:registration, event:, member: create(:member, :paused, group: owner.group), status: :reserved)
          sign_in_as(owner.user)

          get group_path(owner.group)

          expect(response.body).to include "Next rehearsal · in 2 days"
          expect(response.body).not_to include "Request responses"
        end
      end

      it "offers a plain member no Request responses" do
        member = create(:member, :active)
        event = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:registration, event:, member:, status: :reserved)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "No responses requested yet · 1 on the list"
        expect(response.body).not_to include "Request responses"
      end

      # WHY: #459 AC1, AC2 and AC7. The `other` event comes first and the gig before the rehearsal, so a home that read any category, or one card for the soonest event, would draw the wrong events.
      it "draws the next rehearsal and the next gig in a card each, and no other event" do
        member = create(:member, :active)
        create(:event, group: member.group, creator: member, name: "Committee meeting", category: :other, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour)
        gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        rehearsal = confirmed_rehearsal_spanning(member, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(card_ids).to match_array [ rehearsal, gig ].map { ActionView::RecordIdentifier.dom_id(it, :next_up) }
        expect(response.body).not_to include "Committee meeting"
      end

      # WHY: #459 AC10. The gig starts first, so the rehearsal card leading the markup is the screen's order rather than the calendar's.
      it "draws the rehearsal card before the gig card" do
        member = create(:member, :active)
        gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
        rehearsal = confirmed_rehearsal_spanning(member, starts_at: 3.days.from_now, ends_at: 3.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(card_ids).to eq [ rehearsal, gig ].map { ActionView::RecordIdentifier.dom_id(it, :next_up) }
      end

      # WHY: #459 AC3. The running rehearsal began first, so a single card for the soonest event would give it to the rehearsal and leave the gig out.
      it "gives the gig card to a gig under way, with its Happening now kicker" do
        freeze_time do
          member = create(:member, :active)
          confirmed_rehearsal_spanning(member, starts_at: 2.hours.ago, ends_at: 2.hours.from_now)
          gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
          sign_in_as(member.user)

          get group_path(member.group)

          expect(card_text(gig)).to include "Happening now · ends in about 1 hour"
        end
      end

      # WHY: #459 AC11. Both events are ahead, so each card's kicker names its own category rather than the old "Next up".
      it "names each card's category in its kicker" do
        freeze_time do
          member = create(:member, :active)
          rehearsal = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
          gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
          sign_in_as(member.user)

          get group_path(member.group)

          expect([ card_text(rehearsal), card_text(gig) ]).to match [ a_string_including("Next rehearsal · in 2 days"), a_string_including("Next gig · in 5 days") ]
        end
      end

      # WHY: #459 AC8, the same case for the rehearsal card, under a gig that began first.
      it "gives the rehearsal card to a rehearsal under way, with its Happening now kicker" do
        freeze_time do
          member = create(:member, :active)
          create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 2.hours.ago, ends_at: 2.hours.from_now)
          rehearsal = confirmed_rehearsal_spanning(member, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
          sign_in_as(member.user)

          get group_path(member.group)

          expect(card_text(rehearsal)).to include "Happening now · ends in about 1 hour"
        end
      end

      # WHY: #459 AC4. A rehearsal and an `other` event are both ahead, so the gig's slot saying so is what proves neither stands in for a gig.
      it "says no gig is coming up when only a rehearsal and an other event are ahead" do
        member = create(:member, :active)
        confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        create(:event, group: member.group, creator: member, category: :other, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 1.hour)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#no_gig")&.text&.squish).to eq "No gig coming up"
      end

      # WHY: the owner's rule for a slot with no confirmed gig while unconfirmed ones are ahead: it says no confirmed gig is coming and leads to the gigs list with its count, where a slot with no gig at all, above, says no gig and leads nowhere.
      it "says no confirmed gig is coming up, and counts the unconfirmed ones, when only unconfirmed gigs are ahead" do
        member = create(:member, :active)
        create(:event, :gig, group: member.group, creator: member, status: :unconfirmed, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        slot = Nokogiri::HTML(response.body).at_css("#no_gig")
        expect([ slot&.at_css("p")&.text&.squish, slot&.css("a")&.map { [ it.text.squish, it[:href] ] } ]).to eq [ "No confirmed gig coming up", [ [ "All upcoming gigs (1)", group_events_path(member.group, category: %w[ gig ]) ] ] ]
      end

      # WHY: #461 AC1. The link belongs to the gig card alone, so the rehearsal card above it carries no link to the list; the list's own path is compared without its query, since every event link on a card shares its prefix.
      it "ends the gig card with a link to the upcoming gigs, and gives the rehearsal card none" do
        member = create(:member, :active)
        rehearsal = confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        document = Nokogiri::HTML(response.body)
        last = document.at_css("##{ActionView::RecordIdentifier.dom_id(gig, :next_up)} .card-body > :last-child")
        expect([ last.name, last.text.squish, last[:href] ]).to eq [ "a", "All upcoming gigs (1)", group_events_path(member.group, category: %w[ gig ]) ]
        expect(document.css("##{ActionView::RecordIdentifier.dom_id(rehearsal, :next_up)} a").map { URI(it[:href]).path }).not_to include group_events_path(member.group)
      end

      # WHY: the owner's count on the gig card's link, written as #486 writes its tab counts, so a member sees from the home whether the list holds more than the card's own gig. It counts what the link opens: a running or upcoming gig of any status but canceled, so the past gig, the canceled gig, the unconfirmed gig and the rehearsal each prove one edge.
      it "counts on the gig card's link the gigs its list holds" do
        member = create(:member, :active)
        gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
        create(:event, :gig, group: member.group, creator: member, status: :unconfirmed, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
        create(:event, :gig, group: member.group, creator: member, status: :canceled, starts_at: 6.days.from_now, ends_at: 6.days.from_now + 2.hours)
        create(:event, :gig, group: member.group, creator: member, status: :concluded, starts_at: 6.days.ago, ends_at: 6.days.ago + 2.hours)
        confirmed_rehearsal_spanning(member, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(card_text(gig)).to end_with "All upcoming gigs (2)"
      end

      # WHY: the owner's 99+ cap, through `ApplicationHelper#count_label`, reached on the home itself so the row is seen to use it.
      it "caps the gig card's count at 99+" do
        member = create(:member, :active)
        gig = create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 1.day.from_now, ends_at: 1.day.from_now + 2.hours)
        create_list(:event, 99, :gig, group: member.group, creator: member, status: :unconfirmed, starts_at: 5.days.from_now, ends_at: 5.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(card_text(gig)).to end_with "All upcoming gigs (99+)"
      end

      # WHY: #459 AC9.
      it "says no rehearsal is coming up when only a gig is ahead" do
        member = create(:member, :active)
        create(:event, :gig, group: member.group, creator: member, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#no_rehearsal")&.text&.squish).to eq "No rehearsal coming up"
      end

      # WHY: #459 AC5's boundary. The first-run screen is for a group with no events at all, so one whose only event is over gets the two empty slots instead of an invitation to add its first rehearsal.
      it "draws the two empty slots rather than the first-run screen for a group whose only event is past" do
        member = create(:member, :owner)
        create(:event, :rehearsal, group: member.group, creator: member, status: :concluded, starts_at: 3.days.ago, ends_at: 3.days.ago + 2.hours)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "No rehearsal coming up", "No gig coming up"
        expect(response.body).not_to include "Nothing in the diary"
      end

      # WHY: #459 AC5.
      it "shows the first-run screen to an owner whose group has no events" do
        member = create(:member, :owner)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Nothing in the diary"
        expect(response.body).to include "Add your first rehearsal"
        expect(response.body).to include new_group_event_path(member.group)
      end

      # `EventPolicy#create?` is `can_manage?(:events)`, which a plain member does not hold, so the
      # call to action is absent rather than disabled - the epic's rule for every refused control.
      # The heading stays: an empty diary is a fact about the group, not a permission.
      it "offers a plain member the empty heading and nothing to press" do
        member = create(:member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "Nothing in the diary"
        expect(response.body).not_to include "Add your first rehearsal"
        expect(response.body).not_to include new_group_event_path(member.group)
      end

      it "tells the group's only member that nobody else is there yet" do
        member = create(:member, :owner)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include "just you in here so far"
      end

      it "says nothing of the kind once a second person has joined" do
        member = create(:member, :owner)
        create(:member, group: member.group)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).not_to include "just you in here so far"
      end

      it "has lost the scaffold's heading and its button row" do
        member = create(:member, :owner)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).not_to include "Showing group"
        expect(response.body).not_to include "Destroy this group"
        expect(response.body).not_to include "Back to groups"
      end
    end

    # Which of the shell's controls a given reader is offered. This is the layer that answers it,
    # per the duplication rule in `.agents/testing.md`: `spec/system/group_shell_spec.rb` asserts
    # that the chrome paints and that its controls behave, and never which reader sees what.
    #
    # Asserted on the `aria-label`, which is each control's accessible name and the only stable
    # thing about an icon-only button: there is no text to match and the SVG path is the wrong
    # thing to couple to.
    describe "the shell's controls" do
      it "offers the pencil to an owner" do
        member = create(:member, :owner)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).to include 'aria-label="Edit group"'
      end

      # `GroupPolicy#edit?` is the owner's alone - an administrator is refused all three group
      # writes, which is the split `can_manage?` cannot express - so the control is absent rather
      # than disabled, per #235's second acceptance criterion.
      it "offers no pencil to an administrator, who may not edit the group" do
        member = create(:member, :administrator)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).not_to include 'aria-label="Edit group"'
      end

      it "offers no pencil to a plain member" do
        member = create(:member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).not_to include 'aria-label="Edit group"'
      end

      it "offers no pencil to a paused owner" do
        member = create(:member, :paused, :owner)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(response.body).not_to include 'aria-label="Edit group"'
      end

      it "offers the switcher to a reader with a second group" do
        member = create(:member)
        create(:member, user: member.user, group: create(:group))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).css("header details#group-switcher")).to be_present
      end

      it "offers no switcher to a reader with one group" do
        member = create(:member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).css("header details#group-switcher")).to be_empty
      end

      it "heads the screen with the group's name for a member of one group" do
        member = create(:member, group: create(:group, name: "Riverside Choir"))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).css("header h1").map(&:text)).to eq [ "Riverside Choir" ]
      end

      it "heads the screen with the group's name as the switcher for a member of several" do
        member = create(:member, group: create(:group, name: "Harbour Band"))
        create(:member, user: member.user, group: create(:group))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).css("header h1").map(&:text)).to eq [ "Harbour Band" ]
      end

      # `menu-active` colours the reader's current group and says nothing to a screen reader, so
      # the row carries `aria-current` too. Asserted because an accessibility semantic nothing
      # reads is one nothing keeps.
      #
      # The assertion names the row rather than counting the attribute: presence and a count of one
      # are both invariant under marking the wrong group, which is the one mutation the attribute
      # exists to prevent. Watched failing with the comparison inverted, which marked "Harbour
      # Band" as current while the reader was in "Riverside Choir".
      it "marks the reader's current group in the switcher" do
        member = create(:member, group: create(:group, name: "Riverside Choir"))
        create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
        sign_in_as(member.user)

        get group_path(member.group)

        marked = Nokogiri::HTML(response.body).css(%(a[aria-current="true"]))
        expect(marked.map { it[:href] }).to eq [ group_path(member.group) ]
      end

      # A group they have left is not a group they can switch to, so it must not raise the count
      # that decides whether the switcher appears either. Same leak `user.current_groups` closes for
      # the index, read from the shell instead.
      it "offers no switcher for a group the reader has left" do
        member = create(:member)
        create(:member, :inactive, user: member.user, group: create(:group))
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).css("header details#group-switcher")).to be_empty
      end
    end

    describe "the To do reminder" do
      # WHY: GHI-556 AC1.
      it "tells a member asked for a response how many events wait on them" do
        member = create(:member, :active)
        ask_for_a_response(member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder")&.text&.squish).to eq "1 event is waiting on you. View To do"
      end

      # WHY: GHI-556 AC2.
      it "links to the group's To do list" do
        member = create(:member, :active)
        ask_for_a_response(member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder a")&.[]("href")).to eq group_events_path(member.group, scope: "to_do")
      end

      # WHY: GHI-556 AC3.
      it "offers no Dismiss button" do
        member = create(:member, :active)
        ask_for_a_response(member)
        sign_in_as(member.user)

        get group_path(member.group)

        reminder = Nokogiri::HTML(response.body).at_css("#to_do_reminder")
        expect([ reminder.present?, reminder&.css("button, [aria-label='Dismiss']")&.empty? ]).to eq [ true, true ]
      end

      # WHY: GHI-556 AC5.
      it "is not shown to a member with nothing to do" do
        member = create(:member, :active)
        create(:registration, member:, event: create(:event, :from_the_future, group: member.group, status: :confirmed), status: :yes)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder")).to be_nil
      end

      # WHY: GHI-556 AC6. An events administrator may edit every event of the group, so both events waiting on whoever runs them count, and their own question with them.
      it "counts every To do event of the group for a member who may edit the group's events" do
        actor = create(:member, :active, :events_administrator)
        wait_on_whoever_runs_the_events(actor.group, manager: create(:member, :active, group: actor.group))
        ask_for_a_response(actor)
        sign_in_as(actor.user)

        get group_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder span")&.text).to eq "3 events are waiting on you."
      end

      # WHY: GHI-556 AC6. A manager confirms or concludes only the event they manage, so the ended one nobody manages is not theirs.
      it "counts the waiting events a manager manages and their own question" do
        actor = create(:member, :active)
        wait_on_whoever_runs_the_events(actor.group, manager: actor)
        ask_for_a_response(actor)
        sign_in_as(actor.user)

        get group_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder span")&.text).to eq "2 events are waiting on you."
      end

      # WHY: GHI-556 AC6. A member holding no role has only the question put to them.
      it "counts only their own question for a member holding no role" do
        actor = create(:member, :active)
        wait_on_whoever_runs_the_events(actor.group, manager: create(:member, :active, group: actor.group))
        ask_for_a_response(actor)
        sign_in_as(actor.user)

        get group_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder span")&.text).to eq "1 event is waiting on you."
      end

      # WHY: GHI-556 N1. A paused member may not answer, so their To do is empty and nothing reminds them.
      it "is not shown to a paused member asked for a response" do
        member = create(:member, :paused)
        ask_for_a_response(member)
        sign_in_as(member.user)

        get group_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("#to_do_reminder")).to be_nil
      end
    end
  end

  # A failed `update` re-renders `edit` on the persisted record with the rejected attributes still
  # assigned, so the screen's own heading would otherwise read a name the save refused. The header
  # carries the screen's title there rather than the name. Watched failing against `name` in
  # `groups/edit`, where no heading carries the stored name.
  describe "the screen's heading after a refused rename" do
    it "keeps the stored group name" do
      member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
      sign_in_as(member.user)

      patch group_path(member.group), params: { group: { name: "" } }

      expect(response).to have_http_status :unprocessable_content
      expect(headings(response.body)).to include "Riverside Choir"
    end
  end

  describe "GET /groups/new" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get new_group_path

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when successfully signed in" do
      it "shows the new group page" do
        sign_in_as(create(:user))

        get new_group_path

        expect(response).to have_http_status :ok
      end

      it "offers the three types as one control, in the order the wireframe fixes" do
        sign_in_as(create(:user))

        get new_group_path
        radios = Nokogiri::HTML(response.body).css("input[name='group[group_type]']")

        expect(radios.map { it["value"] }).to eq %w[ choir band general ]
        expect(radios.map { it["aria-label"] }).to eq %w[ Choir Band General ]
      end

      # The hostname's answer, shown rather than merely applied on save. The suite's default host
      # carries no brand, so `general` here is `Brand`'s fallback and the branded case is below.
      it "preselects the type the hostname implies" do
        sign_in_as(create(:user))

        get new_group_path
        checked = Nokogiri::HTML(response.body).css("input[name='group[group_type]'][checked]")

        expect(checked.map { it["value"] }).to eq [ "general" ]
      end

      it "preselects the choir on a branded host" do
        host! "chorifico.com"
        sign_in_as(create(:user))

        get new_group_path
        checked = Nokogiri::HTML(response.body).css("input[name='group[group_type]'][checked]")

        expect(checked.map { it["value"] }).to eq [ "choir" ]
      end

      # The one pushed screen outside any group, so the chevron the shell draws for a section root
      # has no group to resolve against and leads to the index instead.
      it "carries a pushed screen's chrome, leading back to the groups index" do
        sign_in_as(create(:user))

        get new_group_path
        document = Nokogiri::HTML(response.body)

        expect(headings(response.body)).to include "New group"
        expect(document.at_css("header a[aria-label='Back']")["href"]).to eq groups_path
      end

      it "offers no back chevron on the index it leads to" do
        sign_in_as(create(:user))

        get groups_path

        expect(Nokogiri::HTML(response.body).css("header a[aria-label='Back']")).to be_empty
      end
    end
  end

  describe "GET /groups/:id/edit" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get edit_group_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get edit_group_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      it "shows the edit group page" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        get edit_group_path(member.group)

        expect(response).to have_http_status :ok
      end

      # `edit?` is a write rule, so the status pre-check refuses a paused owner the form rather than
      # letting them fill it in and refusing the Save.
      it "refuses a paused owner the form" do
        member = create(:member, :paused, :owner)
        sign_in_as(member.user)

        get edit_group_path(member.group)

        expect(response).to redirect_to root_path
      end

      it "states the type rather than offering it, since it is set once" do
        member = create(:member, :active, :owner, group: create(:group, group_type: :choir))
        sign_in_as(member.user)

        get edit_group_path(member.group)

        expect(page_text(response.body)).to include "Choir — set when the group was created"
        expect(Nokogiri::HTML(response.body).css("input[name='group[group_type]']")).to be_empty
      end

      # Frame 2f's rule: a saved place lives on its own route, so this form says where it is and
      # the pencil is the way to change it.
      it "summarises a saved address and sends the pencil to its own route" do
        address = create(:address, name: "Community Hall", street_name: "Obala", building_number: "14", postal_code: "10000", city: "Zagreb")
        member  = create(:member, :active, :owner, group: create(:group, address: address))
        sign_in_as(member.user)

        get edit_group_path(member.group)
        document = Nokogiri::HTML(response.body)

        expect(page_text(response.body)).to include "Community Hall Obala 14, 10000 Zagreb"
        expect(document.at_css("a[aria-label='Correct address']")["href"]).to eq edit_address_path(address)
        expect(document.css("[id^='group_address_attributes_']")).to be_empty
      end

      # The three the block offers and no more: starting a group is not the moment to collect a
      # state code or a pair of coordinates, and #255 finishes the address screens.
      it "writes the address inline for a group that never named a place" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        get edit_group_path(member.group)
        document = Nokogiri::HTML(response.body)

        expect(document.css("[id^='group_address_attributes_']").map { it["id"] })
          .to eq %w[ group_address_attributes_name group_address_attributes_street_name group_address_attributes_building_number group_address_attributes_city ]
        expect(document.css("a[aria-label='Correct address']")).to be_empty
      end

      it "offers the delete to an owner who may destroy the group" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        get edit_group_path(member.group)

        expect(page_text(response.body)).to include "Delete group"
      end

      # The confirm sheet's trigger is a submit button of the delete form, which is what makes the
      # sheet an enhancement rather than the only route: with JavaScript off the click posts the
      # delete straight away. On the edit screen it stands in the form's button row and joins the
      # delete form through its `form` attribute. The markup carries that claim, so it is asserted
      # here rather than in `spec/system/confirm_sheet_spec.rb` - `.rspec` keeps the system suite
      # out of the runner's own run, and this is the one gate a CI job sees.
      it "renders the delete as a form its trigger submits, first in the form's button row" do
        member = create(:member, :owner)
        sign_in_as(member.user)

        get edit_group_path(member.group)

        body = Nokogiri::HTML(response.body)
        id = "#{ActionView::RecordIdentifier.dom_id(member.group, :confirm_delete)}_form"
        expect(body.at_css("form##{id}[action='#{group_path(member.group)}'][method='post'] input[name='_method'][value='delete']")).to be_present
        expect(body.at_css("form[action='#{group_path(member.group)}'] .btn:first-child[type='submit'][form='#{id}']").text.strip).to eq "Delete group"
      end
    end

    context "when signed in as a member who does not own the group" do
      it "refuses an administrator with a redirect rather than a 404" do
        member = create(:member, :active, :administrator)
        sign_in_as(member.user)

        get edit_group_path(member.group)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /groups" do
    # WHY: #472 AC1, a write being refused too, with no page to come back to.
    context "when signed in without a first name and a mobile" do
      it "creates nothing and sends them to the profile form" do
        sign_in_as(create(:user, :not_set_up))

        expect { post groups_path, params: { group: { name: "Riverside Choir" } } }.not_to change(Group, :count)

        expect(response).to redirect_to edit_user_profile_path
      end
    end

    context "when not signed in" do
      # WHY: a redirect can only replay a GET, so a refused POST has nowhere to return to.
      it "redirects to the sign-in page carrying no destination" do
        post groups_path, params: { group: { name: "Choraliers" } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when successfully signed in" do
      it "creates the group" do
        sign_in_as(create(:user))

        expect { post groups_path, params: { group: { name: "Choraliers" } } }
          .to change(Group, :count).by(1)

        expect(response).to redirect_to group_path(Group.sole)
      end

      it "records the owner's first change as active from today, made by themselves (#126 AC8)" do
        travel_to Time.zone.local(2026, 11, 9, 12)
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers" } }

        member = Member.sole
        expect(Member::StatusChange.where(member:).pluck(:status, :starts_on, :updater_id)).to eq [ [ "active", Date.new(2026, 11, 9), member.id ] ]
      end

      it "creates a Member joining the acting user to the group with the owner role" do
        user = create(:user)
        sign_in_as(user)

        expect { post groups_path, params: { group: { name: "Choraliers" } } }
          .to change(Member, :count).by(1)

        member = Member.sole
        expect(member.user).to eq user
        expect(member.group).to eq Group.sole
        expect(member.roles.map(&:name)).to eq [ "owner" ]
      end

      it "lands the creator on the group page instead of a 404" do
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers" } }
        follow_redirect!

        expect(response).to have_http_status :ok
      end

      it "responds :unprocessable_content and creates no records when the group is invalid" do
        sign_in_as(create(:user))

        group_count  = Group.count
        member_count = Member.count

        post groups_path, params: { group: { name: "" } }

        expect(Group.count).to eq group_count
        expect(Member.count).to eq member_count
        expect(response).to have_http_status :unprocessable_content
      end

      # `reject_if` drops an address nobody typed into, so without the seeding in `create` the
      # refused screen loses the whole "Where you meet" block the reader left. The typed case
      # passes either way, which is why this one is the example.
      it "redraws the address block when the refusal came with nothing typed in it" do
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "" } }

        expect(Nokogiri::HTML(response.body).css("[id^='group_address_attributes_']").map { it["id"] })
          .to eq %w[ group_address_attributes_name group_address_attributes_street_name group_address_attributes_building_number group_address_attributes_city ]
      end

      # The segmented control is what this message now hangs on, and the `aria-describedby` is the
      # whole of the claim: the summary saying "fix the highlighted fields" is only true if the
      # field it means is the one carrying the message. Before the control existed there was
      # nowhere to put it and the summary carried the text itself.
      it "puts a refused type under the control that offered it" do
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers", group_type: "orchestra" } }
        document = Nokogiri::HTML(response.body)

        expect(response).to have_http_status :unprocessable_content
        expect(document.at_css("#group_group_type_error").text).to include "Group type is not included in the list"
        expect(document.css("input[name='group[group_type]']").map { it["aria-describedby"] }.uniq)
          .to eq [ "group_group_type_error" ]
      end
    end

    # The suite's default host is `www.example.com`, which carries no brand, so the first example
    # here is the control: without it, the whole wiring could be absent and nothing would say so.
    context "when typing the group from the domain it arrived on" do
      it "types the group general on an unbranded host" do
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers" } }

        expect(Group.sole.group_type).to eq("general")
      end

      it "types the group a choir on chorifico.com" do
        host! "chorifico.com"
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers" } }

        expect(Group.sole.group_type).to eq("choir")
      end

      it "types the group a choir on a subdomain of chorifico.com" do
        host! "www.chorifico.com"
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers" } }

        expect(Group.sole.group_type).to eq("choir")
      end

      it "lets a submitted type win over the domain" do
        host! "chorifico.com"
        sign_in_as(create(:user))

        post groups_path, params: { group: { name: "Choraliers", group_type: "band" } }

        expect(Group.sole.group_type).to eq("band")
      end
    end
  end

  describe "PATCH /groups/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        patch group_path(create(:group)), params: { group: { name: "Renamed" } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and leaves the group unchanged" do
        group = create(:group, name: "Original")
        sign_in_as(create(:user))

        patch group_path(group), params: { group: { name: "Renamed" } }

        expect(response).to have_http_status :not_found
        expect(group.reload.name).to eq "Original"
      end
    end

    context "when signed in as an owner" do
      it "updates the group" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed" } }

        expect(response).to redirect_to group_path(member.group)
        expect(member.group.reload.name).to eq "Renamed"
      end

      it "re-renders the edit page when the group is invalid" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "" } }

        expect(response).to have_http_status :unprocessable_content
      end
    end

    # The distinction ADR 0003 records, and the one the role rules add: a non-member is told
    # nothing and gets the 404 above, while a member who lacks the role is refused plainly. The
    # refusal is the redirect every other denial gets rather than a bare 403 status, because a
    # refused Turbo submission that lands back on its own form looks like a dead button.
    context "when signed in as a member who does not own the group" do
      it "refuses an ordinary member, and does not answer as a missing record does" do
        member = create(:member, :active, group: create(:group, name: "Original"))
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed" } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.group.reload.name).to eq "Original"
      end

      it "refuses an administrator, who administers members and not the group itself" do
        member = create(:member, :active, :administrator, group: create(:group, name: "Original"))
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed" } }

        expect(response).to redirect_to root_path
        expect(member.group.reload.name).to eq "Original"
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and leaves the group unchanged" do
        member = create(:member, :paused, group: create(:group, name: "Original"))
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed" } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.group.reload.name).to eq "Original"
      end

      # The submit arrives from the page that refuses it, which is what a browser actually sends and
      # what an earlier redirect_back_or_to got wrong: the referer is the edit form, so the refused
      # member landed back on it and the button looked dead. Setting HTTP_REFERER is the only way a
      # request spec sees that at all.
      it "does not send the refused member back to the page that refused them" do
        member = create(:member, :paused)
        sign_in_as(member.user)

        patch group_path(member.group),
          params: { group: { name: "Renamed" } },
          headers: { "HTTP_REFERER" => edit_group_url(member.group) }

        expect(response).to redirect_to root_path
      end

      # Asserting the rendered page, not flash[:alert]. The value was present in the hash for months
      # while layouts/_flash rendered only `notice`, so every alert in this application was set and
      # silently dropped - the refusal, and the sign-in rate limiter alongside it.
      it "shows the refusal to the member after the redirect" do
        member = create(:member, :paused)
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed" } }
        follow_redirect!
        follow_redirect!

        expect(request.path).to eq group_path(member.group)
        expect(response.body).to include "You are not allowed to do that."
      end
    end

    # The refusal's own half of the seeding `create` does: a group that never named a place has no
    # address to draw the block from, and this action renders `edit`.
    it "redraws the address block when a refused update came from a group with no place" do
      member = create(:member, :active, :owner)
      sign_in_as(member.user)

      patch group_path(member.group), params: { group: { name: "" } }

      expect(Nokogiri::HTML(response.body).css("[id^='group_address_attributes_']").map { it["id"] })
        .to eq %w[ group_address_attributes_name group_address_attributes_street_name group_address_attributes_building_number group_address_attributes_city ]
    end

    # The case that was missing when the `on: :create` condition was briefly dropped: the callback
    # then ran on update too, so a blank submitted type was filled from the editing domain instead
    # of being refused, and a choir silently became general.
    context "when the submitted type is blank" do
      it "refuses the update rather than retyping the group from the domain" do
        member = create(:member, :active, :owner)
        member.group.update_column(:group_type, Group.group_types[:choir])
        sign_in_as(member.user)

        patch group_path(member.group), params: { group: { name: "Renamed", group_type: "" } }

        expect(response).to have_http_status :unprocessable_content
        expect(member.group.reload.group_type).to eq("choir")
      end
    end
  end

  describe "DELETE /groups/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        create(:group)

        expect { delete group_path(Group.sole) }
          .not_to change(Group, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and does not destroy the group" do
        group = create(:group)
        sign_in_as(create(:user))

        expect { delete group_path(group) }
          .not_to change(Group, :count)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      it "destroys the group" do
        member = create(:member, :active, :owner)
        sign_in_as(member.user)

        expect { delete group_path(member.group) }
          .to change(Group, :count).by(-1)

        expect(response).to redirect_to groups_path
      end
    end

    context "when signed in as a member who does not own the group" do
      it "refuses an administrator and does not destroy the group" do
        member = create(:member, :active, :administrator)
        sign_in_as(member.user)

        expect { delete group_path(member.group) }
          .not_to change(Group, :count)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and does not destroy the group" do
        member = create(:member, :paused)
        sign_in_as(member.user)

        expect { delete group_path(member.group) }
          .not_to change(Group, :count)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end
  end

  # The refusal and a genuinely missing record must be the same response, not merely the same
  # status. `head :not_found` sent zero bytes while an absent id renders the 404 page, so the two
  # were trivially distinguishable by body length and the existence oracle ADR 0003 chose 404 over
  # 403 to close stayed open.
  describe "a refused group and a missing one" do
    # Rendered the way production renders, because the test environment does not: it answers both
    # with its debug page, and two different exceptions produce two different debug pages, so the
    # comparison would fail for a reason that has nothing to do with the oracle. Production renders
    # public/404.html for both, which is the whole point of raising rather than `head`. Restored in
    # an ensure so the suite still passes in any order.
    around do |example|
      original = Rails.application.env_config.slice(
        "action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions"
      )
      Rails.application.env_config["action_dispatch.show_exceptions"] = :all
      Rails.application.env_config["action_dispatch.show_detailed_exceptions"] = false

      example.run
    ensure
      Rails.application.env_config.merge!(original)
    end

    it "answer identically" do
      non_member = create(:member)
      sign_in_as(non_member.user)

      get group_path(create(:group))
      refused = [ response.status, response.body.bytesize ]

      get "/groups/#{Group.maximum(:id) + 1}"
      missing = [ response.status, response.body.bytesize ]

      expect(refused).to eq missing
    end
  end


  # A relation_scope is not a rule, so the pre-checks never run for it: every scope read
  # `user.groups`, which is every group ever joined. The list leaked what the detail page refused.
  describe "an inactive member's group list" do
    it "does not include the group they left" do
      actor = create(:member, :inactive, group: create(:group, name: "Left Behind"))
      sign_in_as(actor.user)

      get groups_path

      # dom_id rather than the name: `_group.html.erb` renders `group.name.upcase`, so asserting
      # the name passes against a page that lists the group in capitals. Watched doing exactly
      # that, with the defect fully restored.
      expect(response.body).not_to include "group_#{actor.group_id}"
    end
  end

  describe "an invited member's group list" do
    it "does not include the group they asked to join" do
      actor = create(:member, :invited, group: create(:group, name: "Not Yet"))
      sign_in_as(actor.user)

      get groups_path

      expect(response.body).not_to include "group_#{actor.group_id}"
    end
  end

  # The ids of the hero cards the last response drew, in the order it drew them.
  def card_ids
    Nokogiri::HTML(response.body).css("[id^=next_up]").map { it["id"] }
  end

  # One hero card's text, squished, so an assertion about its kicker reads that card and not its neighbour.
  def card_text(event)
    Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(event, :next_up)}")&.text&.squish
  end

  # A confirmed rehearsal of this member's group, spanning the instants the caller names, since the card examples above vary that pair: whether an event has started is the whole of what `Group#featured_event` answers differently before and after an event begins. A rehearsal, and named for it, because the home draws a rehearsal card and a gig card, so which one an example reads depends on the category.
  #
  # Not `confirmed_event`, which `spec/requests/events_spec.rb` already holds for a differently shaped thing - it takes `days:` as an offset either side of now, and keeps `running_event` for the started-but-not-ended case the first caller here builds.
  def confirmed_rehearsal_spanning(member, starts_at:, ends_at:)
    create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed,
      starts_at: starts_at, ends_at: ends_at)
  end

  # A confirmed upcoming event of this member's group asking them for a response, the one question every To do example puts.
  def ask_for_a_response(member)
    create(:registration, member:, event: create(:event, :from_the_future, group: member.group, status: :confirmed), status: :response_requested)
  end

  # Two events waiting on whoever runs the group's events: an unconfirmed one ahead that `manager` manages, and an ended one still confirmed that nobody manages.
  def wait_on_whoever_runs_the_events(group, manager:)
    create(:event, :from_the_future, group:, manager:, status: :unconfirmed)
    create(:event, :from_the_past, group:, status: :confirmed)
  end
end
