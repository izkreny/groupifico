require 'rails_helper'

RSpec.describe "Members", type: :request do
  describe "GET /groups/:group_id/members" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get group_members_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get group_members_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an active member" do
      it "shows the members page" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_members_path(member.group)

        expect(response).to have_http_status :ok
      end

      it "lists only members from groups the acting user belongs to" do
        member = create(:member, :active)
        other_member = create(:member)
        sign_in_as(member.user)

        get group_members_path(member.group)

        expect(response.body).to include(ActionView::RecordIdentifier.dom_id(member))
        expect(response.body).not_to include(ActionView::RecordIdentifier.dom_id(other_member))
      end

      # WHY: #508 AC4. The whole row opens the member's screen through its name's stretched link, so it still carries that one link and nothing new for a screen reader or the Tab order to meet.
      it "links each row to its member's screen once, by the name" do
        member = create(:member, :active)
        other  = create(:member, group: member.group, user: create(:user, first_name: "Ana", last_name: "Horvat"))
        sign_in_as(member.user)

        get group_members_path(member.group)

        links = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(other, :row)} a[href='#{group_member_path(member.group, other)}']")
        expect(links.map(&:text)).to eq [ "Ana Horvat" ]
      end

      it "does not say who has not signed in yet" do
        member = create(:member, :active)
        create(:member, group: member.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(member.user)

        get group_members_path(member.group)

        expect(response.body).not_to include "not signed in yet"
      end

      # WHY: GHI-614 AC1.
      it "lists the members on the Active tab in Croatian alphabetical order" do
        reader = create(:member, :active, user: create(:user, first_name: "Ana", last_name: "Ljubić"))
        create(:member, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Čačić"))
        create(:member, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Lukić"))
        create(:member, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Cvitan"))
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        names = Nokogiri::HTML(response.body).css("#members li a.link").map(&:text)
        expect(names).to eq [ "Ana Cvitan", "Ana Čačić", "Ana Lukić", "Ana Ljubić" ]
      end

      # WHY: #484 AC2 and AC7. A plain visit opens on Active, so the paused and the inactive are each on a tab of their own.
      it "opens on the Active tab, listing the active members alone" do
        reader   = create(:member, :active)
        paused   = create(:member, :paused, group: reader.group)
        inactive = create(:member, :inactive, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        page = Nokogiri::HTML(response.body)
        expect(page.css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(reader, :row) ]
        expect(page.at_css("nav[aria-label='Member lists'] a[aria-current=page]").text).to eq "Active (1)"
        expect([ response.body.include?(ActionView::RecordIdentifier.dom_id(paused, :row)), response.body.include?(ActionView::RecordIdentifier.dom_id(inactive, :row)) ]).to eq [ false, false ]
      end

      it "lists the paused members on the Paused tab" do
        reader = create(:member, :active)
        paused = create(:member, :paused, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group, status: "paused")

        expect(Nokogiri::HTML(response.body).css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(paused, :row) ]
      end

      # WHY: GHI-614 AC1.
      it "lists the members on the Paused tab in Croatian alphabetical order" do
        reader = create(:member, :active)
        create(:member, :paused, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Zorić"))
        create(:member, :paused, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Šarić"))
        create(:member, :paused, group: reader.group, user: create(:user, first_name: "Ana", last_name: "Sabo"))
        sign_in_as(reader.user)

        get group_members_path(reader.group, status: "paused")

        names = Nokogiri::HTML(response.body).css("#members li a.link").map(&:text)
        expect(names).to eq [ "Ana Sabo", "Ana Šarić", "Ana Zorić" ]
      end

      # WHY: #484 AC8. Who has left and who is waiting are `MemberPolicy#oversee?` reads, so a member not offered those tabs gets the Active list from their URLs, as an unknown events list degrades to Upcoming.
      it "lists the active members to a member who may not oversee the list opening the Invited or Inactive tab's URL" do
        member = create(:member, :active)
        create(:member, :inactive, group: member.group)
        create(:member, :invited, group: member.group)
        sign_in_as(member.user)

        get group_members_path(member.group, status: "inactive")
        inactive_page = Nokogiri::HTML(response.body)
        get group_members_path(member.group, status: "invited")
        invited_page = Nokogiri::HTML(response.body)

        expect([ inactive_page, invited_page ].map { it.at_css("nav[aria-label='Member lists'] a[aria-current=page]").text }).to eq [ "Active (1)", "Active (1)" ]
        expect([ inactive_page, invited_page ].map { it.css("#members li[id]").map { |row| row["id"] } }).to eq [ [ ActionView::RecordIdentifier.dom_id(member, :row) ] ] * 2
      end

      # WHY: #484 AC8. A role the sheet does not offer narrows nothing.
      it "ignores a role the list does not offer" do
        reader = create(:member, :active)
        sign_in_as(reader.user)

        get group_members_path(reader.group, role: %w[ treasurer ])

        expect([ response.body.include?(ActionView::RecordIdentifier.dom_id(reader, :row)), Nokogiri::HTML(response.body).css("a[aria-label^='Remove ']").size ]).to eq [ true, 0 ]
      end

      # WHY: #484 AC1. The screen's title names it, and the funnel carries no text, so its accessible name is the only label it has.
      it "titles the screen Members, with an icon-only funnel named Filter members" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_members_path(member.group)

        page = Nokogiri::HTML(response.body)
        funnel = page.at_css("button[aria-label='Filter members']")
        expect([ page.at_css("main h2")&.text, funnel.text.strip, funnel.at_css("svg").present? ]).to eq [ "Members", "", true ]
      end

      # WHY: #484 AC3, AC4 and AC5. One sheet, headed and closable like the events sheet, holds every filter a member who may not add people is offered.
      it "offers the filter sheet's Role and Miscellaneous groups and its buttons" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_members_path(member.group)

        sheet = Nokogiri::HTML(response.body).at_css("dialog#member_filter_dialog")
        expect([ sheet.at_css("h2").text, sheet.at_css("form[method=dialog] button[aria-label=Close]").present? ]).to eq [ "Filter members", true ]
        expect(sheet.css("fieldset").map { [ it.at_css("legend").text, it.css("input").map { |input| input["aria-label"] } ] }).to eq [
          [ "Role", [ "Owner", "Administrator", "Events administrator", "Members administrator" ] ], [ "Miscellaneous", [ "Manages events" ] ]
        ]
        expect(sheet.css("button.btn").map { it.text.squish }.last(2)).to eq [ "Clear all", "Show 1 member" ]
      end

      # WHY: #484 AC7. The URL is the only place a filter lives, so a link shows what it names, as a chip.
      it "lists what the URL's filter keeps, showing it as a chip" do
        reader = create(:member, :active)
        owner  = create(:member, :active, :owner, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group, role: %w[ owner ])

        page = Nokogiri::HTML(response.body)
        expect(page.css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(owner, :row) ]
        expect(page.css("a[aria-label^='Remove ']").map { it["aria-label"] }).to eq [ "Remove Owner" ]
      end

      # WHY: #484 AC7. Each tab is a link carrying every filter on, so switching tabs keeps them.
      it "links each tab to its list with every filter still on" do
        reader = create(:member, :active)
        sign_in_as(reader.user)

        get group_members_path(reader.group, status: "paused", role: %w[ owner ], manages: "1")

        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it[:href] }).to eq [
          group_members_path(reader.group, role: %w[ owner ], manages: "1"),
          group_members_path(reader.group, status: "paused", role: %w[ owner ], manages: "1")
        ]
      end

      # WHY: #484 AC14. Every count stops at 99+, so a hundred members read as 99+ on the tab, in its name and on the sheet's button, the noun staying plural.
      it "caps the tab's count and the sheet's at 99+" do
        reader = create(:member, :active)
        create_list(:member, 99, :active, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        page = Nokogiri::HTML(response.body)
        active = page.at_css("nav[aria-label='Member lists'] a[aria-current=page]")
        expect([ active.text, active["aria-label"], page.at_css("dialog#member_filter_dialog button.btn-primary").text.squish ]).to eq [ "Active (99+)", "Active (99+ members)", "Show 99+ members" ]
      end

      # WHY: #484 AC12 and AC13. Each tab counts what it would list with every filter on, zero included, and its name says what the count counts.
      it "names each tab with how many members it would list under the filters on" do
        reader = create(:member, :active, :owner)
        create(:member, :active, group: reader.group)
        create(:member, :paused, :owner, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group, role: %w[ owner ])

        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { [ it.text, it["aria-label"] ] }.first(2)).to eq [ [ "Active (1)", "Active (1 member)" ], [ "Paused (1)", "Paused (1 member)" ] ]
      end

      it "tags each member with the roles they hold, by their short names" do
        reader = create(:member, :active, roles: [ build(:role, name: "members_administrator"), build(:role, name: "administrator") ])
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        row = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(reader, :row)}")
        expect(row.css(".badge").map(&:text)).to eq [ "admin", "members admin" ]
      end

      it "offers a call link only for a member with a mobile, and an email link for everyone" do
        reader  = create(:member, :active)
        with    = create(:member, group: reader.group, user: create(:user, :with_full_profile))
        without = create(:member, group: reader.group, user: create(:user, :not_set_up))
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("##{ActionView::RecordIdentifier.dom_id(with, :row)} a[href^='tel:']")).to be_present
        expect(html.css("##{ActionView::RecordIdentifier.dom_id(without, :row)} a[href^='tel:']")).to be_empty
        expect(html.at_css("##{ActionView::RecordIdentifier.dom_id(without, :row)} a[href='mailto:#{without.email}']")).to be_present
      end

      # WHY: GHI-533 AC3. A member who may not add a person still sees no Invited tab.
      # WHY: #484 AC1 and AC2, and #506 AC5. Adding people and overseeing the list are the members columns', so a member holding no role gets neither the + nor the Invited and Inactive tabs.
      it "offers no +, no edit link, and only the Active and Paused tabs" do
        reader = create(:member, :active)
        other  = create(:member, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group)

        expect(Nokogiri::HTML(response.body).css("[aria-label='Add member'], #add_member_dialog")).to be_empty
        expect(response.body).not_to include edit_group_member_path(reader.group, other)
        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to eq %w[ Active Paused ]
      end
    end

    context "when signed in as a members administrator" do
      # WHY: #506 AC1, one + opening the dialog that holds the join link, with no join link control beside it and no link to the invite page.
      it "offers one + holding the join link, and no separate join link control" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        html = Nokogiri::HTML(response.body)
        expect(html.css("[aria-label='Add member']").map(&:name)).to eq %w[ button ]
        expect(html.css("[aria-label='Join link']")).to be_empty
        expect(html.at_css("#add_member_dialog turbo-frame#join_link")).to be_present
        expect(response.body).not_to include new_group_member_path(actor.group)
      end

      # WHY: #506 AC2, the dialog's heading and its two sections in order, the invitation asking for an address and nothing else.
      it "heads the +'s dialog Add member, inviting by email above sharing the join link" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        dialog = Nokogiri::HTML(response.body).at_css("#add_member_dialog")
        controls = dialog.at_css("form[action='#{group_members_path(actor.group)}']").css("input:not([type=hidden]), select, textarea, button")
        expect(dialog.css("h2, h3").map { it.text.strip }).to eq [ "Add member", "Invite by email", "Share join link" ]
        expect(controls.map { [ it.name, it["type"], it.text.strip ] }).to eq [ [ "input", "email", "" ], [ "button", "submit", "Send invitation" ] ]
      end

      # WHY: #506 AC4, a line under each way in saying how the person gets in, the email field's description among them.
      it "says under each way in how the person gets in" do
        actor = create(:member, :active, :members_administrator)
        JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        dialog = Nokogiri::HTML(response.body).at_css("#add_member_dialog")
        expect(dialog.at_css("##{dialog.at_css("#invite_by_email_email")["aria-describedby"]}").text).to eq "They sign in through a link mailed to them, fill in their profile, and join with one click on the group's join page."
        expect(dialog.at_css("##{dialog.at_css("#join_link_url")["aria-describedby"]}").text).to eq "Whoever opens it signs in through a link mailed to them, fills in their profile, and joins with one click on the group's join page."
      end

      # WHY: #445 AC4, since the join link row marks the columns that add a person.
      it "shows the join link to a members administrator" do
        actor = create(:member, :active, :members_administrator)
        token = JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#join_link_url")["value"]).to eq new_join_request_url(token:)
      end

      # WHY: GHI-534 AC3. The tab is reached at `?status=invited`.
      # WHY: GHI-533 AC2. The Invited tab lists exactly the invitees the Pending tab listed.
      # WHY: #505 AC4, an invitee under Invited only.
      it "lists an invitee under Invited alone" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)
        active_rows = Nokogiri::HTML(response.body).css("#members li[id]").map { it["id"] }
        get group_members_path(actor.group, status: "invited")

        expect(active_rows).not_to include ActionView::RecordIdentifier.dom_id(invitee, :row)
        expect(Nokogiri::HTML(response.body).css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(invitee, :row) ]
      end

      # WHY: GHI-534 AC3. The tab's old name is no tab any more, so an old link lands on the Active list as any unknown tab does.
      it "lists the active members and no invitee at the old ?status=pending" do
        actor = create(:member, :active, :members_administrator)
        create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "pending")

        expect(Nokogiri::HTML(response.body).css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(actor, :row) ]
      end

      # WHY: N7's Resend on an invitee's row, a plane whose dialog names where the invitation goes.
      it "offers to resend an invitee's invitation" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_name: "Casey", last_name: "Moreno", email: "casey@example.com"))
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "invited")
        row = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(invitee, :row)}")

        expect(row.at_css(%(form[action="#{group_member_invitation_path(actor.group, invitee)}"] button))["aria-label"]).to eq "Resend invitation to Casey Moreno"
        expect(row.at_css("dialog").text.squish).to include "Send Casey Moreno the invitation again? It goes to casey@example.com."
      end

      it "marks a member who has never signed in" do
        actor = create(:member, :active, :members_administrator)
        added = create(:member, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        row = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(added, :row)}")
        expect(row.text).to include "not signed in yet"
      end

      # The mark is asked of `MemberPolicy#oversee?`, a read, so a paused member keeps it.
      it "still marks a member who has never signed in while the member is paused" do
        actor = create(:member, :paused, :members_administrator)
        added = create(:member, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        row = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(added, :row)}")
        expect(row.text).to include "not signed in yet"
      end

      it "lists the inactive members on the Inactive tab" do
        actor    = create(:member, :active, :members_administrator)
        inactive = create(:member, :inactive, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "inactive")

        expect(response.body).to include ActionView::RecordIdentifier.dom_id(inactive, :row)
      end

      # WHY: GHI-614 AC1.
      it "lists the members on the Inactive tab in Croatian alphabetical order" do
        actor = create(:member, :active, :members_administrator)
        create(:member, :inactive, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Žužul"))
        create(:member, :inactive, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Zorić"))
        create(:member, :inactive, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Đurić"))
        create(:member, :inactive, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Džaja"))
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "inactive")

        names = Nokogiri::HTML(response.body).css("#members li a.link").map(&:text)
        expect(names).to eq [ "Ana Džaja", "Ana Đurić", "Ana Zorić", "Ana Žužul" ]
      end

      # WHY: GHI-614 AC1.
      it "lists the members on the Invited tab in Croatian alphabetical order" do
        actor = create(:member, :active, :members_administrator)
        create(:member, :invited, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Njegovan"))
        create(:member, :invited, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Ćurić"))
        create(:member, :invited, group: actor.group, user: create(:user, first_name: "Ana", last_name: "Novak"))
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "invited")

        names = Nokogiri::HTML(response.body).css("#members li a.link").map(&:text)
        expect(names).to eq [ "Ana Ćurić", "Ana Novak", "Ana Njegovan" ]
      end

      it "still lists the inactive members while the member is paused" do
        actor    = create(:member, :paused, :members_administrator)
        inactive = create(:member, :inactive, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "inactive")

        expect(response.body).to include ActionView::RecordIdentifier.dom_id(inactive, :row)
      end

      it "leaves unmarked a member who has signed in" do
        actor  = create(:member, :active, :members_administrator)
        joined = create(:member, group: actor.group, user: create(:user, first_signed_in_at: 1.day.ago))
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        row = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(joined, :row)}")
        expect(row.text).not_to include "not signed in yet"
      end

      # WHY: #484 AC1. The + carries no text, so its accessible name is the only label it has, and the old count line goes with the old title row.
      it "offers an icon-only + named Add member, and no member count" do
        actor = create(:member, :active, :members_administrator)
        create(:member, :paused, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        plus = Nokogiri::HTML(response.body).at_css("button[aria-label='Add member']")
        expect([ plus.text.strip, plus.at_css("svg").present? ]).to eq [ "", true ]
        expect(response.body).not_to include "2 members"
      end

      # WHY: the owner's pick on #486: the + first, then the funnel.
      it "draws the + and the funnel in that order" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        buttons = Nokogiri::HTML(response.body).css("main h2 + div > a[aria-label], main h2 + div > div > button[aria-label], main h2 + div > button[aria-label]")
        expect(buttons.map { it["aria-label"] }).to eq [ "Add member", "Filter members" ]
      end

      # WHY: #484 AC2. Invited and Inactive are the tabs of a member who may add people.
      it "offers each member's edit form and the Active, Paused, Invited and Inactive tabs" do
        actor = create(:member, :active, :members_administrator)
        other = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("a[href='#{edit_group_member_path(actor.group, other)}']")).to be_present
        expect(html.css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to eq %w[ Active Paused Invited Inactive ]
      end

      # WHY: #484 AC4. Who has not signed in yet is the overseers' read, as the row's mark is.
      it "offers the Not signed in yet filter, narrowing the list to the members who have never signed in" do
        actor  = create(:member, :active, :members_administrator, user: create(:user, first_signed_in_at: 1.day.ago))
        added  = create(:member, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get group_members_path(actor.group, not_signed_in: "1")

        page = Nokogiri::HTML(response.body)
        expect(page.css("dialog#member_filter_dialog fieldset").last.css("input").map { it["aria-label"] }).to eq [ "Manages events", "Not signed in yet" ]
        expect(page.css("#members li[id]").map { it["id"] }).to eq [ ActionView::RecordIdentifier.dom_id(added, :row) ]
      end

      it "offers no + while the reader is paused" do
        actor = create(:member, :paused, :members_administrator)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("[aria-label='Add member']")).to be_empty
      end

      it "keeps the Invited and Inactive tabs and offers no edit link while the member is paused" do
        actor = create(:member, :paused, :members_administrator)
        other = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(response.body).not_to include edit_group_member_path(actor.group, other)
        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to eq %w[ Active Paused Invited Inactive ]
      end
    end

    # The three columns the members table marks for adding, changing and removing a member are
    # `owner`, `administrator` and `members_administrator`; the last is proven above.
    context "when signed in as an owner" do
      it "offers the +, each member's edit form and the Inactive tab" do
        actor = create(:member, :active, :owner)
        other = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("[aria-label='Add member']")).to be_present
        expect(response.body).to include edit_group_member_path(actor.group, other)
        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to include "Inactive"
      end

      it "offers to create a join link while there is none" do
        actor = create(:member, :active, :owner)
        sign_in_as(actor.user)

        get group_members_path(actor.group)
        document = Nokogiri::HTML(response.body)

        expect(document.at_css("form[action='#{group_join_link_path(actor.group)}'] button").text.squish).to eq "Create new join link"
        expect(document.css("#join_link_url")).to be_empty
      end

      # WHY: #445 AC1, and the owner's call on #453 that the link stays copyable for as long as it is on.
      it "shows a join link that is on, ready to copy" do
        actor = create(:member, :active, :owner)
        token = JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#join_link_url")["value"]).to eq new_join_request_url(token:)
      end

      it "offers to regenerate or delete a join link that exists" do
        actor = create(:member, :active, :owner)
        JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)
        document = Nokogiri::HTML(response.body)

        expect(document.css("form[action='#{group_join_link_path(actor.group)}'] button").map { it.text.squish }).to eq [ "Regenerate link", "Delete link" ]
      end

      # WHY: #445 AC4, since creating, regenerating or deleting the link is a write a paused owner is refused, so no dead form is offered.
      it "shows no join link while the owner is paused" do
        actor = create(:member, :paused, :owner)
        JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("#add_member_dialog, #join_link_heading, #join_link_url")).to be_empty
      end
    end

    # WHY: #445 AC4, one example per column the join link row leaves blank, each with a link on so its absence is the page's choice.
    context "when signed in as a member who may not add a person" do
      it "shows no join link to a member holding no role" do
        actor = create(:member, :active)
        JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("#add_member_dialog, #join_link_heading, #join_link_url")).to be_empty
      end

      it "shows no join link to an events administrator" do
        actor = create(:member, :active, :events_administrator)
        JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("#add_member_dialog, #join_link_heading, #join_link_url")).to be_empty
      end
    end

    context "when signed in as an administrator" do
      # WHY: #445 AC4, since the join link row marks the columns that add a person.
      it "shows the join link to an administrator" do
        actor = create(:member, :active, :administrator)
        token = JoinLink.mint(actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).at_css("#join_link_url")["value"]).to eq new_join_request_url(token:)
      end

      it "offers the +, each member's edit form and the Inactive tab" do
        actor = create(:member, :active, :administrator)
        other = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("[aria-label='Add member']")).to be_present
        expect(response.body).to include edit_group_member_path(actor.group, other)
        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to include "Inactive"
      end
    end

    context "when signed in as an events administrator" do
      it "offers no +, no edit link and no Inactive tab" do
        actor = create(:member, :active, :events_administrator)
        other = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group)

        expect(Nokogiri::HTML(response.body).css("[aria-label='Add member']")).to be_empty
        expect(response.body).not_to include edit_group_member_path(actor.group, other)
        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map { it.text[/\A\w+/] }).to eq %w[ Active Paused ]
      end
    end
  end

  describe "GET /groups/:group_id/members/:id" do
    # A member active from 2 Jan, paused from 1 Jun and active again from 14 Sep 2026, each change written by `updater`, with today 28 Nov 2026.
    def three_periods(updater)
      travel_to Time.zone.local(2026, 1, 2, 12)
      member = create(:member, :active, group: updater.group)
      travel_to Time.zone.local(2026, 11, 28, 12)
      member.change_status(:paused, starts_on: Date.new(2026, 6, 1), updater:)
      member.change_status(:active, starts_on: Date.new(2026, 9, 14), updater:)
      member
    end

    def history_rows(html) = html.css("#status_history table tbody tr").map { |row| row.css("td").first(4).map { it.text.squish } }

    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member)

        get group_member_path(member.group, member)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        member = create(:member)
        sign_in_as(create(:user))

        get group_member_path(member.group, member)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an active member" do
      it "shows the member page" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get group_member_path(member.group, member)

        expect(response).to have_http_status :ok
      end

      # WHY: GHI-568 AC1.
      it "returns 404 on the page of a member who has left, for a member holding no role" do
        viewer = create(:member, :active)
        target = create(:member, :inactive, group: viewer.group)
        sign_in_as(viewer.user)

        get group_member_path(target.group, target)

        expect(response).to have_http_status :not_found
      end

      # WHY: GHI-568 AC1.
      it "returns 404 on the page of a member who has left, for an events administrator" do
        viewer = create(:member, :active, :events_administrator)
        target = create(:member, :inactive, group: viewer.group)
        sign_in_as(viewer.user)

        get group_member_path(target.group, target)

        expect(response).to have_http_status :not_found
      end

      # WHY: GHI-477 AC2.
      it "draws no status history for a member holding no role" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("main").text).to include target.full_name
        expect(html.at_css("#status_history")).to be_nil
      end

      # WHY: GHI-477 AC2.
      it "draws no status history for an events administrator" do
        reader = create(:member, :active, :events_administrator)
        target = create(:member, :active, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("main").text).to include target.full_name
        expect(html.at_css("#status_history")).to be_nil
      end

      it "shows the member's email, mobile and status" do
        reader = create(:member, :active)
        target = create(:member, :active, :events_administrator, group: reader.group,
          user: create(:user, :with_full_profile), created_at: Time.zone.local(2024, 3, 14))
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.css("dd").map { it.text.strip }).to eq [ target.email, target.mobile_phone ]
        expect(html.css("##{ActionView::RecordIdentifier.dom_id(target)} .badge").map(&:text)).to eq [ "active" ]
      end

      # WHY: GHI-594 AC1; the avatar beside three rows: the name with its pencil, Joined with its calendar fact icon, then the badges.
      it "heads the page with the avatar beside the name and its pencil, the joined date, then the badges" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group, created_at: Time.zone.local(2024, 3, 14))
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        rows = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(target)} > .avatar + div > *")
        expect(rows.map { it.text.squish }).to eq [ target.full_name, "Joined 14 Mar 2024", "active" ]
        expect(rows[0].at_css("a[aria-label='Edit']")["href"]).to eq edit_group_member_path(target.group, target)
        expect(rows[1].at_css("svg.size-icon-inline.text-icon-muted")).to be_present
      end

      # WHY: GHI-594 AC2; the status in its own colour, alone now that GHI-547 moved the roles to the Roles tab.
      it "draws the status badge in the success soft style for an active member, with no role badge beside it" do
        reader = create(:member, :active)
        target = create(:member, :active, :owner, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        badges = Nokogiri::HTML(response.body).css("##{ActionView::RecordIdentifier.dom_id(target)} .badge").map { [ it.text, it["class"] ] }
        expect(badges).to eq [ [ "active", "badge badge-sm badge-soft badge-success" ] ]
      end

      # WHY: #370 AC1 and AC3; each copy button sits in its value's row, carries the whole value for the clipboard and says whose value it copies.
      it "offers a copy button in the email's row and the mobile's, named for the member" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group, user: create(:user, :with_full_profile))
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        buttons = Nokogiri::HTML(response.body).css("dd span + button")
        expect(buttons.map { it["aria-label"] }).to eq [ "Copy #{target.full_name}'s email", "Copy #{target.full_name}'s mobile number" ]
        expect(buttons.map { it.ancestors("dd").first["data-clipboard-content-value"] }).to eq [ target.email, target.mobile_phone ]
      end

      # WHY: #370 AC5; the email trims once it can be copied, so its mailto link carries the whole of it in the `title`.
      it "carries the member's whole email in its title" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).at_css("dd a[href^='mailto:']")["title"]).to eq target.email
      end

      # WHY: GHI-594 AC4; each contact is one row: its fact icon, the value as a plain underlined link, then its copy button.
      it "draws the email and the mobile as a fact icon, a mailto or tel link, then the copy button" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group, user: create(:user, :with_full_profile))
        target.profile.update!(mobile_phone: "+385 91 234 5678")
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        rows = Nokogiri::HTML(response.body).css("dd > div")
        expect(rows.map { |row| row.css("svg.text-icon-muted, a, button").map(&:name) }).to eq [ %w[ svg a button ], %w[ svg a button ] ]
        expect(rows.map { [ it.at_css("a")["href"], it.at_css("a").text, it.at_css("a")["class"].split.include?("link") ] }).to eq [ [ "mailto:#{target.email}", target.email, true ], [ "tel:%2B385%2091%20234%205678", "+385 91 234 5678", true ] ]
      end

      # WHY: GHI-594 AC5.
      it "draws the email row alone for a member without a mobile" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group, user: create(:user, :not_set_up))
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("dl > div").map { it.text.squish }).to eq [ "Email #{target.email}" ]
      end

      # WHY: GHI-594 AC6; the labels leave the screen but not the description list, so a screen reader still hears each before its value.
      it "labels the email and the mobile for a screen reader, each before its value" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group, user: create(:user, :with_full_profile))
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        rows = Nokogiri::HTML(response.body).css("dl > div")
        expect(rows.map { |row| row.element_children.map { [ it.name, (it.text.strip if it.name == "dt") ] } }).to eq [ [ [ "dt", "Email" ], [ "dd", nil ] ], [ [ "dt", "Mobile number" ], [ "dd", nil ] ] ]
        expect(rows.css("dt[hidden], dt[aria-hidden]")).to be_empty
      end

      # WHY: #370 AC4; a member without a mobile has no mobile to copy, just as they have none to call.
      it "offers no mobile copy button for a member without a mobile" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group, user: create(:user, :not_set_up))
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("button[aria-label^='Copy ']").map { it["aria-label"] }).to eq [ "Copy #{target.full_name}'s email" ]
      end

      it "lists the events the member manages, earliest first" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group)
        create(:event, group: reader.group, manager: target, name: "Autumn concert", starts_at: 3.weeks.from_now, ends_at: 3.weeks.from_now + 2.hours)
        create(:event, group: reader.group, manager: target, name: "Tuesday rehearsal", starts_at: 1.week.from_now, ends_at: 1.week.from_now + 2.hours)
        sign_in_as(reader.user)

        get group_member_path(target.group, target, tab: "manages")

        expect(Nokogiri::HTML(response.body).css("#manages li a").map(&:text)).to eq [ "Tuesday rehearsal", "Autumn concert" ]
      end

      # WHY: #368; a managed event's name trims, since it links to the event's screen, so the link carries it whole in the `title`.
      it "carries each managed event's whole name in its link's title" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group)
        create(:event, group: reader.group, manager: target, name: "The Extraordinarily Long Named Spring Concert")
        sign_in_as(reader.user)

        get group_member_path(target.group, target, tab: "manages")

        expect(Nokogiri::HTML(response.body).at_css("#manages li a")["title"]).to eq "The Extraordinarily Long Named Spring Concert"
      end

      it "leaves Manages out for a member who manages nothing" do
        reader = create(:member, :active)
        sign_in_as(reader.user)

        get group_member_path(reader.group, reader)

        expect(response.body).not_to include "Manages"
      end

      # WHY: GHI-547 AC1; a member holding no role sees no status history, so with nothing managed or created Roles (0) is the one tab, open.
      it "draws the Roles tab alone, open, when the member has nothing else to show" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.css("main nav.tabs a").map { [ it.text, it["aria-label"], it["aria-current"] ] }).to eq [ [ "Roles (0)", "Roles (0 roles)", "page" ] ]
        expect(html.at_css("#roles")).to be_present
      end

      # WHY: GHI-547 AC1; the count is the roles the member holds.
      it "counts the roles the member holds on the Roles tab" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("main nav.tabs a[aria-current=page]").map(&:text)).to eq [ "Roles (2)" ]
      end

      # WHY: GHI-547 AC2.
      it "lists the roles the member holds, each with its description, and no other role and no switch" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        rows = html.css("#roles tbody tr").map { |row| row.css("td").map { it.text.squish } }
        expect(rows).to eq [ [ "Events administrator Manages the group's events.", "Manages the group's events." ], [ "Members administrator Manages the group's members.", "Manages the group's members." ] ]
        expect(html.css("#roles input, #roles form")).to be_empty
      end

      # WHY: GHI-547 AC3.
      it "says the member holds no roles when they hold none" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("#roles").text.squish).to eq "#{target.full_name} holds no roles."
        expect(html.css("#roles table")).to be_empty
      end

      # WHY: GHI-594 AC8; a tab the member may not see stays undrawn even when the URL names it.
      it "opens Roles for a tab the URL names that the member may not see" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        create(:event, group: reader.group, manager: target)
        sign_in_as(reader.user)

        get group_member_path(target.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(html.css("main nav.tabs a").map { [ it.text, it["aria-current"] ] }).to eq [ [ "Roles (0)", "page" ], [ "Manages (1)", nil ] ]
        expect(html.at_css("#status_history")).to be_nil
      end

      # WHY: GHI-595 AC1; a member holding no role sees the Created tab, named with its count and the noun it counts.
      it "draws a Created tab, named with its count, to a member holding no role" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        create_list(:event, 2, group: reader.group, creator: target)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        tabs = Nokogiri::HTML(response.body).css("main nav.tabs a").map { [ it.text, it["aria-label"], it["href"] ] }
        expect(tabs).to eq [ [ "Roles (0)", "Roles (0 roles)", group_member_path(target.group, target, tab: "roles") ], [ "Created (2)", "Created (2 events)", group_member_path(target.group, target, tab: "created") ] ]
      end

      # WHY: GHI-595 AC2; managing an event someone else created draws Manages alone.
      it "draws no Created tab for a member who created no event" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        create(:event, group: reader.group, manager: target)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("main nav.tabs a").map(&:text)).to eq [ "Roles (0)", "Manages (1)" ]
      end

      # WHY: GHI-595 AC3; the member also manages an event, so the picked tab, not the first drawn, is what opens Created.
      it "lists the events the member created on the Created tab, soonest first, each opening its event" do
        reader = create(:member, :active)
        target = create(:member, :active, group: reader.group)
        create(:event, group: reader.group, manager: target, name: "Managed only", starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
        autumn = create(:event, group: reader.group, creator: target, name: "Autumn concert", starts_at: 3.weeks.from_now, ends_at: 3.weeks.from_now + 2.hours)
        tuesday = create(:event, group: reader.group, creator: target, name: "Tuesday rehearsal", starts_at: 1.week.from_now, ends_at: 1.week.from_now + 2.hours)
        sign_in_as(reader.user)

        get group_member_path(target.group, target, tab: "created")

        links = Nokogiri::HTML(response.body).css("#created li a").map { [ it.text, it["href"] ] }
        expect(links).to eq [ [ "Tuesday rehearsal", group_event_path(reader.group, tuesday) ], [ "Autumn concert", group_event_path(reader.group, autumn) ] ]
      end

      it "offers no edit link and no removal" do
        reader = create(:member, :active)
        target = create(:member, group: reader.group)
        sign_in_as(reader.user)

        get group_member_path(target.group, target)

        expect(response.body).not_to include edit_group_member_path(target.group, target)
        expect(Nokogiri::HTML(response.body).css("form[action='#{group_member_path(target.group, target)}']")).to be_empty
      end
    end

    # The mark belongs to the members list alone, per #208's criterion.
    context "when signed in as a members administrator" do
      # WHY: GHI-547 AC4.
      it "offers no role switch" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("#roles input, #roles form")).to be_empty
      end

      it "offers the edit link and leaves removal to the edit screen" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(response.body).to include edit_group_member_path(target.group, target)
        expect(Nokogiri::HTML(response.body).css("form[action='#{group_member_path(target.group, target)}']")).to be_empty
      end

      # WHY: GHI-568 AC2.
      it "shows the page of a member who has left" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :inactive, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(response).to have_http_status :ok
      end

      # WHY: GHI-477 AC1.
      it "lists the member's changes newest first, each with its status, start, end and who last wrote it" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        expect(history_rows(Nokogiri::HTML(response.body))).to eq [
          [ "active", "14 Sep 2026", "—no end yet", actor.short_name ],
          [ "paused", "1 Jun 2026", "13 Sep 2026", actor.short_name ],
          [ "active", "2 Jan 2026", "31 May 2026", target.short_name ]
        ]
      end

      # WHY: GHI-594 AC2.
      it "draws an invited member's status badge in the info soft style" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        expect(Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(target)} .badge")["class"]).to eq "badge badge-sm badge-soft badge-info"
      end

      # WHY: GHI-594 AC2.
      it "draws a paused member's status badge in the warning soft style" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :paused, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        expect(Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(target)} .badge")["class"]).to eq "badge badge-sm badge-soft badge-warning"
      end

      # WHY: GHI-594 AC2; a member who has left keeps the ghost style, with no colour.
      it "draws an inactive member's status badge in the ghost style" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :inactive, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        expect(Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(target)} .badge")["class"]).to eq "badge badge-sm badge-ghost"
      end

      # WHY: GHI-594 AC3; the history's badges take the header's colours.
      it "colours each status badge in the history table as the header does" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        badges = Nokogiri::HTML(response.body).css("#status_history table tbody .badge").map { [ it.text, it["class"] ] }
        expect(badges).to eq [ [ "active", "badge badge-sm badge-soft badge-success" ], [ "paused", "badge badge-sm badge-soft badge-warning" ], [ "active", "badge badge-sm badge-soft badge-success" ] ]
      end

      # WHY: GHI-477 AC1.
      it "draws each period on the phone's timeline with its shared month and year written once" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        periods = Nokogiri::HTML(response.body).css("#status_history .timeline-end .text-xs:first-of-type").map(&:text)
        expect(periods).to eq [ "Since 14 Sep 2026", "1 Jun – 13 Sep 2026", "2 Jan – 31 May 2026" ]
      end

      # WHY: GHI-477 AC1; the column and the line name the `updater`, per ADR 0008.
      it "labels whoever last wrote each change as its updater, on the table and the timeline" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(html.css("#status_history thead th").map { it.text.squish }.first(4)).to eq [ "Status", "From", "To", "Updated by" ]
        expect(html.css("#status_history .timeline-end .text-muted").map { it.text.squish }).to eq [ "Updated by #{actor.short_name}", "Updated by #{actor.short_name}", "Updated by #{target.short_name}" ]
      end

      # WHY: GHI-477 AC1.
      it "links whoever last wrote a change to their own page, and names nobody for a change whose writer was deleted" do
        actor  = create(:member, :active, :members_administrator)
        writer = create(:member, :active, :members_administrator, group: actor.group)
        target = three_periods(writer)
        writer.destroy!
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(history_rows(html).map(&:last)).to eq [ "", "", target.short_name ]
        expect(html.css("#status_history table a.link").map { it["href"] }).to eq [ group_member_path(actor.group, target) ]
      end

      # WHY: GHI-477 AC1.
      it "offers the add button and a pencil per change" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("#status_history a[href='#{new_group_member_status_change_path(actor.group, target)}']").text.squish).to eq "Add status change"
        expect(html.css("#status_history table a[aria-label^='Edit']").map { it["aria-label"] }).to eq [ "Edit active from 14 Sep 2026", "Edit paused from 1 Jun 2026", "Edit active from 2 Jan 2026" ]
      end

      # WHY: GHI-594 AC7, in GHI-547 AC1's order; the lists' tabs, each named with its count and the noun it counts.
      it "draws Roles, Status history and Manages as tabs, in that order, each named with its count" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        create_list(:event, 2, group: actor.group, manager: target)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        tabs = Nokogiri::HTML(response.body).css("main nav.tabs a").map { [ it.text, it["aria-label"], it["href"] ] }
        expect(tabs).to eq [ [ "Roles (0)", "Roles (0 roles)", group_member_path(actor.group, target, tab: "roles") ], [ "Status history (3)", "Status history (3 changes)", group_member_path(actor.group, target, tab: "status_history") ], [ "Manages (2)", "Manages (2 events)", group_member_path(actor.group, target, tab: "manages") ] ]
      end

      # WHY: GHI-595 AC1, in GHI-547 AC1's order.
      it "draws Created between Status history and Manages" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        create(:event, group: actor.group, creator: target, manager: target)
        create(:event, group: actor.group, creator: target)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        expect(Nokogiri::HTML(response.body).css("main nav.tabs a").map(&:text)).to eq [ "Roles (0)", "Status history (1)", "Created (2)", "Manages (1)" ]
      end

      # WHY: GHI-594 AC9 and GHI-547 AC1; Roles opens first, and only its panel is drawn.
      it "opens Roles first, drawing its panel alone" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        create(:event, group: actor.group, manager: target)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.css("main nav.tabs a[aria-current=page]").map(&:text)).to eq [ "Roles (0)" ]
        expect([ html.at_css("#roles").present?, html.at_css("#manages"), html.at_css("#status_history") ]).to eq [ true, nil, nil ]
      end

      # WHY: GHI-594 AC9.
      it "draws the Status history panel alone once its tab is picked" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        create(:event, group: actor.group, manager: target)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(html.css("main nav.tabs a[aria-current=page]").map(&:text)).to eq [ "Status history (1)" ]
        expect([ html.at_css("#status_history").present?, html.at_css("#manages") ]).to eq [ true, nil ]
      end

      # WHY: GHI-594 AC8; a member who manages nothing gets no Manages tab.
      it "draws no Manages tab for a member who manages nothing" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target)

        expect(Nokogiri::HTML(response.body).css("main nav.tabs a").map { [ it.text, it["aria-current"] ] }).to eq [ [ "Roles (0)", "page" ], [ "Status history (1)", nil ] ]
      end

      # WHY: GHI-594 AC8; a tab the URL names that is not drawn opens the first tab drawn rather than answering 404.
      it "opens the first tab drawn for a tab the URL names that is not drawn" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "manages")

        expect(Nokogiri::HTML(response.body).css("main nav.tabs a[aria-current=page]").map(&:text)).to eq [ "Roles (0)" ]
      end

      # WHY: GHI-594 AC10.
      it "puts Add status change at the top of the Status history panel" do
        actor  = create(:member, :active, :members_administrator)
        target = three_periods(actor)
        sign_in_as(actor.user)

        get group_member_path(actor.group, target, tab: "status_history")

        first = Nokogiri::HTML(response.body).at_css("#status_history").element_children.first
        expect([ first.name, first.text.squish, first["href"] ]).to eq [ "a", "Add status change", new_group_member_status_change_path(actor.group, target) ]
      end

      it "leaves the mark off the page of a member who has never signed in" do
        actor = create(:member, :active, :members_administrator)
        added = create(:member, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get group_member_path(actor.group, added)

        expect(response.body).not_to include "not signed in yet"
      end
    end

    context "when signed in as an owner" do
      # WHY: GHI-547 AC4.
      it "offers a switch per role, on for the roles the member holds, and Save roles" do
        actor  = create(:member, :active, :owner)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        form = Nokogiri::HTML(response.body).at_css("#roles form[action='#{group_member_roles_path(target.group, target)}']")
        switches = form.css("input[type=checkbox][role=switch][name='member[roles][]']")
        expect(switches.map { [ it["value"], it["checked"].present? ] }).to eq [ [ "owner", false ], [ "administrator", false ], [ "events_administrator", true ], [ "members_administrator", false ] ]
        expect(form.css("tbody tr td:first-child label").map(&:text)).to eq [ "Owner", "Administrator", "Events administrator", "Members administrator" ]
        expect(form.at_css("button").text.squish).to eq "Save roles"
      end

      # WHY: GHI-547 AC4; each switch is described by its role's sentence, and each row names the narrower roles it greys.
      it "describes each switch with its role's sentence and names the narrower roles it implies" do
        actor = create(:member, :active, :owner)
        sign_in_as(actor.user)

        get group_member_path(actor.group, actor)

        html = Nokogiri::HTML(response.body)
        descriptions = html.css("#roles input[role=switch]").map { html.at_css("##{it["aria-describedby"]}").text }
        implied = html.css("#roles [data-role-implications-target=role]").map { JSON.parse(it["data-implies"]) }
        expect(descriptions).to eq [ "Manages everything, including the group itself and members' roles.", "Manages members and events.", "Manages the group's events.", "Manages the group's members." ]
        expect(implied).to eq [ %w[administrator events_administrator members_administrator], %w[events_administrator members_administrator], [], [] ]
      end

      # WHY: GHI-477 AC2.
      it "draws the member's status history" do
        actor  = create(:member, :active, :owner)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target, tab: "status_history")

        expect(history_rows(Nokogiri::HTML(response.body)).size).to eq 1
      end

      it "offers the edit link" do
        actor  = create(:member, :active, :owner)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(response.body).to include edit_group_member_path(target.group, target)
      end
    end

    context "when signed in as an administrator" do
      # WHY: GHI-547 AC4.
      it "offers no role switch" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("#roles input, #roles form")).to be_empty
      end

      # WHY: GHI-477 AC2.
      it "draws the member's status history" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target, tab: "status_history")

        expect(history_rows(Nokogiri::HTML(response.body)).size).to eq 1
      end

      it "offers the edit link" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(response.body).to include edit_group_member_path(target.group, target)
      end
    end

    context "when signed in as an events administrator" do
      # WHY: GHI-547 AC4.
      it "offers no role switch" do
        actor  = create(:member, :active, :events_administrator)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).css("#roles input, #roles form")).to be_empty
      end
    end

    context "when signed in as a paused owner" do
      # WHY: GHI-547 AC4; a paused owner may not write, so they read the roles held.
      it "offers no role switch" do
        actor  = create(:member, :paused, :owner)
        create(:member, :active, :owner, group: actor.group)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.css("#roles input, #roles form")).to be_empty
        expect(html.css("#roles tbody tr td:first-child span.font-semibold").map(&:text)).to eq [ "Events administrator" ]
      end
    end

    context "when signed in as a paused members administrator" do
      # WHY: GHI-477 AC2.
      it "draws the history, which is a read, with no add button and no pencil" do
        actor  = create(:member, :paused, :members_administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(target.group, target, tab: "status_history")

        html = Nokogiri::HTML(response.body)
        expect(history_rows(html).size).to eq 1
        expect(html.css("#status_history a.btn")).to be_empty
      end
    end

    context "when signed in as a paused member" do
      it "shows the member page" do
        target = create(:member)
        viewer = create(:member, :paused, group: target.group)
        sign_in_as(viewer.user)

        get group_member_path(target.group, target)

        expect(response).to have_http_status :ok
      end
    end

    context "when signed in as an inactive member" do
      it "returns 404, exactly like a non-member" do
        target = create(:member)
        viewer = create(:member, :inactive, group: target.group)
        sign_in_as(viewer.user)

        get group_member_path(target.group, target)

        expect(response).to have_http_status :not_found
      end
    end
  end

  describe "GET /groups/:group_id/members/new" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        get new_group_member_path(create(:group))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        sign_in_as(create(:user))

        get new_group_member_path(create(:group))

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      # WHY: #505 AC5, the invitation asking for an email and nothing else, even of the one column that may grant roles.
      it "asks for the address alone, offering no status and no role" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        get new_group_member_path(owner.group)

        fields = Nokogiri::HTML(response.body).css("form input[name^='member['], form select[name^='member[']").map { it["name"] }.uniq
        expect(fields).to eq [ "member[email]" ]
      end
    end

    context "when signed in as a members administrator" do
      it "asks for the new member's email address" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        expect(Nokogiri::HTML(response.body).css("input[type=email][name='member[email]']")).to be_one
      end

      it "titles and heads the page Invite by email" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        expect(Nokogiri::HTML(response.body).at_css("title").text).to eq "Invite by email"
        expect(headings(response.body)).to include "Invite by email"
      end

      # The paper plane every invitation draws, read off its own drawing, rather than the check a save draws.
      it "sends the invite under the paper plane" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        submit = Nokogiri::HTML(response.body).at_css("form button.btn-primary[type=submit]")
        expect([ submit.text.strip, submit.at_css("svg path")["d"] ]).to eq [ "Send invitation", File.read(Rails.root.join("app/assets/svg/icons/heroicons/mini/paper-airplane.svg"))[/ d="([^"]+)"/, 1] ]
      end

      it "offers no role checkboxes" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        expect(Nokogiri::HTML(response.body).css("[name='member[roles][]']")).to be_empty
      end
    end

    context "when signed in as an administrator" do
      it "offers no role checkboxes" do
        member = create(:member, :active, :administrator)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        expect(Nokogiri::HTML(response.body).css("[name='member[roles][]']")).to be_empty
      end
    end

    context "when signed in as a member who cannot add anybody" do
      it "refuses the form rather than offering one the submission would reject" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get new_group_member_path(member.group)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "GET /groups/:group_id/members/:id/edit" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member)

        get edit_group_member_path(member.group, member)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        member = create(:member)
        sign_in_as(create(:user))

        get edit_group_member_path(member.group, member)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      it "offers every role as a checkbox, ticking the ones the member holds" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :events_administrator, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_path(member.group, member)

        boxes = Nokogiri::HTML(response.body).css("input[type=checkbox][name='member[roles][]']")
        expect(boxes.map { it["value"] }).to eq [ "owner", "administrator", "events_administrator", "members_administrator" ]
        expect(boxes.select { it["checked"] }.map { it["value"] }).to eq [ "events_administrator" ]
      end

      it "describes each role box with what it grants, and names the narrower ones it implies" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        get edit_group_member_path(owner.group, owner)

        html  = Nokogiri::HTML(response.body)
        hints = html.css("input[name='member[roles][]'][type=checkbox]").map { html.at_css("##{it["aria-describedby"]}").text }
        rows  = html.css("[data-role-implications-target=role]").map { JSON.parse(it["data-implies"]) }
        expect(hints).to eq [ "Manages everything, including the group itself and members' roles.", "Manages members and events.", "Manages the group's events.", "Manages the group's members." ]
        expect(rows).to eq [ %w[administrator events_administrator members_administrator], %w[events_administrator members_administrator], [], [] ]
      end

      it "offers Remove, first in the form's button row" do
        actor  = create(:member, :active, :owner)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        trigger = Nokogiri::HTML(response.body).at_css("form[action='#{group_member_path(target.group, target)}'] .btn:first-child[type='submit']")
        expect([ trigger["form"], trigger.text.strip ]).to eq [ "#{ActionView::RecordIdentifier.dom_id(target, :confirm_delete)}_form", "Remove" ]
      end
    end

    context "when signed in as a members administrator" do
      it "shows the edit member page without an email field, since a membership keeps its user" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get edit_group_member_path(member.group, member)

        expect(response).to have_http_status :ok
        expect(Nokogiri::HTML(response.body).css("[name='member[email]']")).to be_empty
      end

      it "offers Remove" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).at_css("form[action='#{group_member_path(target.group, target)}'] button").text.strip).to eq "Remove"
      end

      # WHY: the roles are the form's only field, and this column may not grant one, so a Save would save nothing.
      it "draws the member's name and Remove alone, the removal being the page's only write" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("main h2").text).to eq target.full_name
        expect(html.css("main input[name='_method']").map { it["value"] }).to eq [ "delete" ]
      end

      it "refuses the form while the member is paused" do
        actor  = create(:member, :paused, :members_administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        expect(response).to redirect_to root_path
      end

      it "offers no role checkboxes" do
        member = create(:member, :active, :members_administrator)
        sign_in_as(member.user)

        get edit_group_member_path(member.group, member)

        expect(Nokogiri::HTML(response.body).css("[name='member[roles][]']")).to be_empty
      end
    end

    context "when signed in as an administrator" do
      # WHY: the roles are the form's only field, and this column may not grant one, so a Save would save nothing.
      it "draws the member's name and Remove alone, the removal being the page's only write" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("main h2").text).to eq target.full_name
        expect(html.css("main input[name='_method']").map { it["value"] }).to eq [ "delete" ]
      end

      it "offers no role checkboxes, so never an owner box" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(member.group, member)

        expect(Nokogiri::HTML(response.body).css("[name='member[roles][]']")).to be_empty
      end

      it "offers Remove" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_path(target.group, target)

        expect(Nokogiri::HTML(response.body).at_css("form[action='#{group_member_path(target.group, target)}'] button").text.strip).to eq "Remove"
      end
    end

    context "when signed in as a member who cannot change anybody" do
      it "refuses the form" do
        member = create(:member, :active)
        sign_in_as(member.user)

        get edit_group_member_path(member.group, member)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /groups/:group_id/members" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        group = create(:group)

        post group_members_path(group), params: { member: { email: create(:user).email } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and does not create the membership - closing the self-promotion path" do
        group = create(:group)
        user  = create(:user)
        sign_in_as(user)

        expect { post group_members_path(group), params: { member: { email: user.email } } }
          .not_to change(Member, :count)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      # WHY: #505 AC5, the invitation taking an address and nothing else, so a status or a role posted with it changes nothing.
      it "invites the person invited and holding no role, whatever status and roles are posted" do
        actor   = create(:member, :active, :owner)
        invitee = create(:user)
        sign_in_as(actor.user)

        post group_members_path(actor.group), params: { member: { email: invitee.email, status: "active", roles: [ "events_administrator" ] } }

        member = actor.group.members.preloaded.find_by!(user: invitee)
        expect(member).to be_invited
        expect(member.roles).to be_empty
      end
    end

    context "when signed in as a members administrator" do
      # WHY: #505 AC1, the invitee an invited member of the group, sent the invitation rather than a welcome.
      it "invites the person as an invited member and emails them the invitation" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:user)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: invitee.email } } }
          .to change(Member, :count).by(1)
          .and have_enqueued_mail(MemberMailer, :invitation)

        member = Member.find_by!(user: invitee, group: actor.group)
        expect(member).to be_invited
        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end

      it "names the invitee in the notice as a link to their member page" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        post group_members_path(actor.group), params: { member: { email: "new.person@example.com" } }
        follow_redirect!

        link = Nokogiri::HTML(response.body).at_css("#notice a")
        expect([ link.text, link["href"] ]).to eq [ "new.person@example.com", group_member_path(actor.group, actor.group.members.invited.sole) ]
      end

      it "records the invitee's first change as invited from today, made by whoever invited them (#126 AC3)" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)
        travel_to Time.zone.local(2026, 11, 9, 12)

        post group_members_path(actor.group), params: { member: { email: "new.person@example.com" } }

        member = actor.group.members.find_by!(user: User.find_by!(email: "new.person@example.com"))
        expect(Member::StatusChange.where(member:).pluck(:status, :starts_on, :updater_id)).to eq [ [ "invited", Date.new(2026, 11, 9), actor.id ] ]
      end

      it "creates the user too when no account holds the address" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: "new.person@example.com" } } }
          .to change(User, :count).by(1)

        expect(actor.group.members.where(user: User.find_by!(email: "new.person@example.com"))).to exist
      end

      it "refuses an address that already belongs to the group, saying so and emailing nobody" do
        actor    = create(:member, :active, :members_administrator)
        existing = create(:member, group: actor.group)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: existing.user.email } } }
          .not_to have_enqueued_mail(MemberMailer, :invitation)

        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include "already belongs to a member of this group"
      end

      it "re-renders the new page when the member is invalid" do
        actor = create(:member, :active, :members_administrator)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: "" } } }
          .not_to change(Member, :count)

        expect(response).to have_http_status :unprocessable_content
      end
    end

    context "when signed in as an administrator" do
      it "adds a member" do
        actor   = create(:member, :active, :administrator)
        invitee = create(:user)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: invitee.email } } }
          .to change(Member, :count).by(1)
      end
    end

    context "when signed in as a member who cannot add anybody" do
      it "refuses and creates nobody" do
        actor   = create(:member, :active)
        invitee = create(:user)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: invitee.email } } }
          .not_to change(Member, :count)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and does not create the membership" do
        actor = create(:member, :paused)
        invitee = create(:user)
        sign_in_as(actor.user)

        expect { post group_members_path(actor.group), params: { member: { email: invitee.email } } }
          .not_to change(Member, :count)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "PATCH /groups/:group_id/members/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member)

        patch group_member_path(member.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and leaves the member unchanged" do
        member = create(:member)
        sign_in_as(create(:user))

        patch group_member_path(member.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to have_http_status :not_found
        expect(member.reload.roles).to be_empty
      end
    end

    context "when signed in as an owner" do
      it "grants a member their roles" do
        owner  = create(:member, :active, :owner)
        member = create(:member, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "administrator", "events_administrator" ] } }

        expect(response).to redirect_to group_member_path(member.group, member)
        expect(member.reload.roles.map(&:name)).to contain_exactly("administrator", "events_administrator")
      end

      it "refuses a posted role name outside the vocabulary, leaving the roles alone" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "bogus" ] } }

        expect(response).to have_http_status :unprocessable_content
        expect(member.reload.roles.map(&:name)).to eq [ "administrator" ]
      end

      it "revokes every role when the form posts none" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(member.group, member)
        expect(member.reload.roles).to be_empty
      end

      it "saves their own form posting the roles they already hold, as the group's only owner" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_path(owner.group, owner), params: { member: { roles: [ "", "owner" ] } }

        expect(flash[:alert]).to be_nil
        expect(flash[:notice]).to eq "Member was successfully updated."
      end

      it "grants a role posted twice exactly once" do
        owner  = create(:member, :active, :owner)
        member = create(:member, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "administrator", "administrator" ] } }

        expect(response).to redirect_to group_member_path(member.group, member)
        expect(member.reload.roles.map(&:name)).to eq [ "administrator" ]
      end

      it "makes another member an owner" do
        owner  = create(:member, :active, :owner)
        member = create(:member, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "owner" ] } }

        expect(member.reload).to be_owner
      end
    end

    context "when signed in as a members administrator" do
      it "ignores a posted group_id, leaving the membership in its own group" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, group: actor.group)
        other_group = create(:group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { group_id: other_group.id } }

        expect(member.reload.group).to eq actor.group
      end

      it "ignores a posted user_id, leaving the membership with the user it had" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, group: actor.group)
        original_user = member.user
        other_user = create(:user)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { user_id: other_user.id } }

        expect(member.reload.user).to eq original_user
      end

      it "ignores a posted email, leaving the membership with the user it had" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, group: actor.group)
        original_user = member.user
        other_user = create(:user)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { email: other_user.email } }

        expect(member.reload.user).to eq original_user
      end
    end

    context "when signed in as an administrator" do
      it "saves a form posting the roles the member already holds, which grants nothing" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to group_member_path(member.group, member)
        expect(member.reload.roles.map(&:name)).to eq [ "events_administrator" ]
      end

      it "cannot grant a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(member.reload.roles).to be_empty
      end

      it "cannot revoke a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(member.reload.roles.map(&:name)).to eq [ "events_administrator" ]
      end
    end

    context "when revoking the last owner's role" do
      it "refuses and leaves the role in place" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_path(owner.group, owner), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(owner.group, owner)
        expect(flash[:alert]).to be_present
        expect(owner.reload).to be_owner
      end
    end

    context "when signed in as a member who cannot change anybody" do
      it "refuses and leaves the member unchanged" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { status: "paused" } }

        expect(response).to redirect_to root_path
        expect(member.reload).to be_active
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and leaves the member unchanged" do
        member = create(:member)
        actor = create(:member, :paused, group: member.group)
        sign_in_as(actor.user)

        patch group_member_path(member.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end
    end
  end

  describe "DELETE /groups/:group_id/members/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member)

        expect { delete group_member_path(member.group, member) }
          .not_to change(Member, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and does not destroy the member" do
        member = create(:member)
        sign_in_as(create(:user))

        expect { delete group_member_path(member.group, member) }
          .not_to change(Member, :count)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as a members administrator" do
      it "destroys the member" do
        target = create(:member)
        actor = create(:member, :active, :members_administrator, group: target.group)
        sign_in_as(actor.user)

        expect { delete group_member_path(target.group, target) }
          .to change(Member, :count).by(-1)

        expect(response).to redirect_to group_members_path(target.group)
      end
    end

    # A group must keep an owner whoever is asking, so the last one is refused even to themselves.
    # The refusal is a message rather than a 500: Member throws :abort, and the controller turns the
    # RecordNotDestroyed that follows into something the acting member can act on.
    context "when the removal would leave the group without an owner" do
      it "refuses, says why, and keeps the member" do
        owner = create(:member, :active, :owner)
        create(:member, group: owner.group)
        sign_in_as(owner.user)

        expect { delete group_member_path(owner.group, owner) }
          .not_to change(Member, :count)

        expect(response).to redirect_to group_member_path(owner.group, owner)
        expect(flash[:alert]).to be_present
      end

      it "allows it once a second owner exists" do
        owner = create(:member, :active, :owner)
        create(:member, :owner, group: owner.group)
        sign_in_as(owner.user)

        expect { delete group_member_path(owner.group, owner) }
          .to change(Member, :count).by(-1)
      end
    end

    context "when signed in as a member who cannot remove anybody" do
      it "refuses and removes nobody" do
        target = create(:member)
        actor = create(:member, :active, group: target.group)
        sign_in_as(actor.user)

        expect { delete group_member_path(target.group, target) }
          .not_to change(Member, :count)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and does not destroy the member" do
        target = create(:member)
        actor = create(:member, :paused, group: target.group)
        sign_in_as(actor.user)

        expect { delete group_member_path(target.group, target) }
          .not_to change(Member, :count)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end
  end

  # An invited member is seen only by the columns that add a person, and nobody changes or removes one through the member form, per docs/AUTHORIZATION.md.
  describe "an invited member" do
    def row_of(member) = Nokogiri::HTML(response.body).at_css("##{ActionView::RecordIdentifier.dom_id(member, :row)}")

    context "when signed in as an owner" do
      it "lists them on the Invited tab, with no edit link" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get group_members_path(owner.group, status: "invited")

        expect(row_of(invited)).to be_present
        expect(response.body).not_to include edit_group_member_path(owner.group, invited)
      end

      # WHY: GHI-533 AC1. The invitees' tab reads "Invited" with its count, where "Pending" was.
      # WHY: #484 AC12. An invited member is counted on the Invited tab alone.
      it "counts them on the Invited tab, not the Active one" do
        owner = create(:member, :active, :owner)
        create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get group_members_path(owner.group)

        expect(Nokogiri::HTML(response.body).css("nav[aria-label='Member lists'] a").map(&:text).values_at(0, 2)).to eq [ "Active (1)", "Invited (1)" ]
      end

      it "shows their page" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get group_member_path(owner.group, invited)

        expect(response.body).to include invited.email
      end

      it "draws no edit link on their page" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get group_member_path(owner.group, invited)

        expect(response.body).not_to include edit_group_member_path(owner.group, invited)
      end

      it "refuses their edit form" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_path(owner.group, invited)

        expect(response).to redirect_to root_path
      end

      it "refuses to change them, leaving them invited" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_path(owner.group, invited), params: { member: { status: "active" } }

        expect(response).to redirect_to root_path
        expect(invited.reload).to be_invited
      end

      it "refuses to remove them" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        delete group_member_path(owner.group, invited)

        expect(response).to redirect_to root_path
        expect(Member.exists?(invited.id)).to be true
      end
    end

    context "when signed in as a members administrator" do
      it "lists them on the Invited tab, with no edit link" do
        actor   = create(:member, :active, :members_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "invited")

        expect(row_of(invited)).to be_present
        expect(response.body).not_to include edit_group_member_path(actor.group, invited)
      end

      it "shows their page" do
        actor   = create(:member, :active, :members_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_member_path(actor.group, invited)

        expect(response.body).to include invited.email
      end

      it "refuses to change or remove them, leaving them invited" do
        actor   = create(:member, :active, :members_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_path(actor.group, invited), params: { member: { status: "active" } }
        expect(response).to redirect_to root_path

        delete group_member_path(actor.group, invited)
        expect(response).to redirect_to root_path
        expect(invited.reload).to be_invited
      end
    end

    context "when signed in as an events administrator" do
      it "neither lists them nor shows their page" do
        actor   = create(:member, :active, :events_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get group_members_path(actor.group, status: "invited")
        expect(row_of(invited)).to be_nil

        get group_member_path(actor.group, invited)
        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as a member holding no role" do
      it "neither lists them nor shows their page" do
        reader  = create(:member, :active)
        invited = create(:member, :invited, group: reader.group)
        sign_in_as(reader.user)

        get group_members_path(reader.group)
        expect(row_of(invited)).to be_nil

        get group_member_path(reader.group, invited)
        expect(response).to have_http_status :not_found
      end
    end
  end

  describe "the To do reminder" do
    # WHY: GHI-556 AC4. Only the group's home screen reminds.
    it "is not shown on the members list" do
      member = create(:member, :active)
      create(:registration, member:, event: create(:event, :from_the_future, group: member.group, status: :confirmed), status: :response_requested)
      sign_in_as(member.user)

      get group_members_path(member.group)

      expect([ response.body.include?("Members"), Nokogiri::HTML(response.body).at_css("#to_do_reminder") ]).to eq [ true, nil ]
    end
  end
end
