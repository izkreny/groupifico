# WHY: a helper that asks `allowed_to?` runs in a helper spec on `ActionView::TestCase::TestController`, which Action Policy wires to a `current_user` this application never defines, so it gets the context `ApplicationController` declares and an example signs a member in by setting `Current.session`.
ActionView::TestCase::TestController.authorize :user, through: -> { Current.user }
