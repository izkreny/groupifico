> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: name nameless members from their email (#536)

## Approach

`UserProfile#full_name` keeps its one fallback and only reshapes it (N1): the part before the `@` is split on `.`, empty pieces dropped, and each piece run through `String#capitalize`, then joined with a space. `initials`, `short_name`, `Member`'s delegation and every sort on `full_name.downcase` read that method, so AC2 and the members list follow without code of their own.

`capitalize` rather than `upcase_first` changes nothing in practice, since `User` normalizes the email to lower case before it is stored. Only `.` splits (N2), so `_`, `-` and `+` stay inside a word. Empty pieces are dropped because `URI::MailTo::EMAIL_REGEXP`, which `User` validates against, admits a leading or doubled dot such as `.new..person@example.com`, and those would otherwise draw a leading or doubled space. A blank email, reachable only on an unsaved user, answers an empty name rather than raising.

The comments in `app/controllers/members_controller.rb` and `app/models/event.rb` that say the name falls back to the address stay true and stay out of the diff.

## Steps

- ::S1:: Reshape the fallback in `UserProfile#full_name` in `app/models/user_profile.rb`, and update the examples whose literal fallback the change makes false: in `spec/models/user_profile_spec.rb` the `#full_name` one becomes AC1 (`new.person@example.com` reads "New Person"), the `#initials` one becomes AC2 ("NP"), the `#short_name` one reads "New Person"; in `spec/models/member_spec.rb` `fresh.signup@example.com` reads "Fresh Signup". Add to `#full_name` AC3 (`casey@example.com` reads "Casey"), an N2 example (`new_person-x+tag@example.com` reads "New_person-x+tag"), an example for a leading and doubled dot (`.new..person@example.com` reads "New Person"), tag the both-names example AC4, and add an AC4 example where a name typed in lower case stays as typed ("nick cave"); one `feat:` commit

Every example that proves a criterion carries a `GHI-536 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-08_GHI-536_name-from-email.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-08_GHI-536_name-from-email.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/user_profile_spec.rb spec/models/member_spec.rb` passes, the AC1, AC2, AC3, N2, dotted-edge, `#short_name` and `Member#full_name` examples watched failing against the pre-fix `full_name`, which answers the part as typed; the AC4 examples, which pass pre-fix, watched failing on two mutations: `full_name` always answering from the address (the both-names example), and capitalising every word of a given name (the lower-case example)
- ::V4:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether "New Person" reads right for addresses whose part before the `@` is not a name, such as `info@` or `band.booking@`; that is the owner's call on real data.

## Open questions

None.

## Settled

None yet.
