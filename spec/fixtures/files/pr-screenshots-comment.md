> 🤖 Written by AI --- read/modified by izkreny! 🤓
>
> via `bin/pr-screenshots`, screenshots per criterion

Seen as an owner, on the development data.

### AC1, AC3 - the dialog opens

The dialog asks before it cancels.

| | Before | After |
| --- | --- | --- |
| Desktop | ![Before, desktop: no dialog](./s1-before-desktop.png)<br>`/groups/:group_id/events/:id` | ![After, desktop: the dialog](./s1-after-desktop.png)<br>`/groups/:group_id/events/:id` |
| Phone | ![Before, phone: no dialog](./s1-before-phone.png)<br>`/groups/:group_id/events/:id` | ![After, phone: the dialog](./s1-after-phone.png)<br>`/groups/:group_id/events/:id` |

### AC2 - the sign-in page

| | Before | After |
| --- | --- | --- |
| Desktop | ![Before, desktop](./s2-before-desktop.png)<br>`/session/new` | ![After, desktop](./s2-after-desktop.png)<br>`/session/new` |
| Phone | ![Before, phone](./s2-before-phone.png)<br>`/session/new` | ![After, phone](./s2-after-phone.png)<br>`/session/new` |

### AC4 - the new screen

| | Before | After |
| --- | --- | --- |
| Desktop | No such screen before this branch. | ![After, desktop](./s3-after-desktop.png)<br>`/groups/:id/history` |
| Phone | No such screen before this branch. | ![After, phone](./s3-after-phone.png)<br>`/groups/:id/history` |

### AC5 - members who may not cancel

An absence, proven by `spec/requests/events_spec.rb`.
