> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Give address cancel a way back

Issue #564. The address form's Cancel always leads to the address page, which draws neither a back chevron nor the tabs, so a member who came from the group edit form is stranded there.

## Approach

The link that opens the form says where it was opened from, through the `return_to` parameter the app already has: `Authentication#return_to` in `app/controllers/concerns/authentication.rb` answers it through `url_from`, so an off-site value is dropped, and `app/views/user_profiles/_form.html.erb` already carries it through a refused save in a hidden field. No JavaScript and no referer: after a refused save the referer is the form itself.

The address page gets a back chevron to the home of the group the place belongs to, `Address#owning_group`, which is one group whether the place is its home address or only its events use it. A chevron rather than the tabs, because the tabs come with the group's whole header and dock, which is more than this defect asks for.

## Assumptions

- The "Correct place" screen's back chevron follows Cancel, because two ways out of one form that lead to different screens would be the same defect again.
- Save keeps landing on the address page, which shows the correction and now has its way up.
- The event form's "Correct it" opens the form in a new tab and passes no `return_to`: its Cancel lands on the address page as before, now with a chevron, while the event form stays open in its own tab.

## Steps

- ::S1:: Write the specs first and run them against the unchanged code: in `spec/requests/addresses_spec.rb` where Cancel and the chevron lead with a `return_to`, with an off-site one and after a refused save, and where the address page's chevron leads for a home address and for a place only events use; in `spec/requests/groups_spec.rb` the pencil's link, whose existing example asserts the exact href and changes with it; in `spec/system/group_form_spec.rb` Cancel landing back on the group edit form, directly and after a refused save, and the existing pencil example's path; in `spec/system/address_detail_spec.rb` the chevron landing on the group's home
- ::S2:: Pass `return_to` from the pencil in `app/views/groups/_form.html.erb`, and read it in `app/views/addresses/_form.html.erb` for Cancel and a hidden field, and in `app/views/addresses/edit.html.erb` for the chevron, each falling back to the address page
- ::S3:: Give `app/views/addresses/show.html.erb` its back chevron to the owning group's home
- ::S4:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-27_GHI-564_address-cancel-way-back.md`
- ::V2:: `bin/rspec spec/requests/addresses_spec.rb spec/requests/groups_spec.rb`, with the new examples for a `return_to`, for a refused save, for the pencil's link and for the address page's chevron watched failing on the code before S2 and S3
- ::V3:: The off-site `return_to` example, which passes on the code before S2, watched failing with `return_to` in `app/views/addresses/_form.html.erb` and `app/views/addresses/edit.html.erb` replaced by `params[:return_to]`
- ::V4:: `bin/rspec spec/system/group_form_spec.rb spec/system/address_detail_spec.rb spec/system/address_edit_page_spec.rb`, with the new Cancel and chevron examples watched failing on the code before S2 and S3, and the one after a refused save watched failing again with the hidden field removed
- ::V5:: `bin/ci`, the repository's one local gate, browser suite included
- ::V6:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can judge whether the group's home is where a member expects the address page's chevron to lead; that is the owner's to read on screen.

## Open questions

None. The choices this plan makes on its own are under `## Assumptions`.
