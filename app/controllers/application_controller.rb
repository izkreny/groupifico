class ApplicationController < ActionController::Base
  include Authentication
  include ProfileSetup
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  # WHY: an outcome that is neither something done nor something failed, such as a press the row's state already answered, gets its own flash type rather than borrowing `alert`'s red.
  # WHY: `to_do` is the alert after a request without email, whose parts cross the redirect as a hash in the JSON cookie; its own type lets the layout tell it apart by name rather than by the value's Ruby class.
  add_flash_types :info, :to_do

  # Every `form_with` in the application draws its fields through `AppFormBuilder#field`, nested
  # `fields_for` builders included, so the field pattern arrives without a `builder:` per form.
  default_form_builder AppFormBuilder

  # This application has no `current_user`; the acting user is reached through `Current.session`.
  authorize :user, through: -> { Current.user }

  # Set here rather than in the two controllers that create groups, because `SignUp.redeem!` is a
  # class method with no request in reach: threading the domain down to it would put an argument
  # through the transaction that finishes a sign-up. One `before_action` covers both routes.
  before_action { Current.brand = Brand.new(request.domain) }

  # Raises ActionPolicy::UnauthorizedAction when an action completes without an authorize! call.
  # It counts authorize! only: authorized_scope bumps a separate counter and does not satisfy this
  # guard, which is why #172 enables verify_authorized_scoped only: :index alongside it.
  #
  # This is an after_action, so it reports a forgotten check rather than preventing one: the action
  # has already run and its writes have committed by the time it raises. It is a tripwire for the
  # window in which controllers still carry skips, not a substitute for authorizing before acting.
  verify_authorized

  # Counts authorized_scope calls the way verify_authorized counts authorize! calls, and raises
  # when an index completes without one. Bare it would also fire on show, edit, update and destroy,
  # which scope nothing, so it is constrained to the one action where an unscoped collection is
  # the leak.
  #
  # `if:` rather than `only:`: `only:` makes Rails check every controller for a literal `index`
  # method and raise if one is missing (`raise_on_missing_callback_actions`, on in this app), which
  # would break every controller with no index action at all - `SessionsController`, `SignInsController`,
  # and the rest. A runtime condition asks no such question; it is simply never true for them.
  verify_authorized_scoped if: -> { action_name == "index" }

  rescue_from ActionPolicy::Unauthorized, with: :deny_access
  # AuthorizationContextMissing is a sibling of Unauthorized rather than a descendant, so the line
  # above cannot catch it. It is raised when a policy is built with no Current.user, which reads as
  # a refusal rather than a fault, so it lands on the same handler.
  rescue_from ActionPolicy::AuthorizationContextMissing, with: :deny_access

  # WHY: `:n_plus_one_only` leaves rows fetched off a model class and records a preload brought in
  # unmarked, so a list's per-row lazy read would pass every spec. The list each index scopes goes
  # through here - `verify_authorized_scoped` above refuses an index that skips it - so marking the
  # scope here covers it without a call site having to remember. The guard counts one call per
  # action, so a second list an index builds, and a list a show action builds, do not come through.
  def authorized_scope(...) = super.strict_loading

  private
    # Branches on the denial's own reason rather than on the controller. A policy that denies for
    # non-membership sets details[:not_found] before calling deny!, per ApplicationPolicy - that is
    # the record does not exist for this user, so it answers exactly as a missing record does.
    #
    # Raising what a missing record raises, rather than `head :not_found`, because the status alone
    # is not the answer: `head` sends a zero-length body while a genuinely absent id renders
    # public/404.html, so the two 404s were trivially distinguishable and the existence oracle
    # ADR 0003 chose 404 over 403 to close stayed open. Measured before the change - refused: 0
    # bytes, missing: 233346 bytes. Raising makes it the same code path rather than an imitation
    # of it, and closes the blank page on this branch of the handler too. Everything else - a paused member attempting to write - belongs and is refused
    # with a redirect carrying an alert, so a denied link or Turbo submission does not look broken.
    #
    # root_path rather than redirect_back_or_to, deliberately. The refusing page is almost always
    # the referer - a paused member submits the edit form they were allowed to read - so redirecting
    # back lands them on the form that just refused them, which is indistinguishable from the button
    # doing nothing. Caught in a browser, not by a spec: a request spec sends no Referer, so
    # redirect_back_or_to fell through to root_path there and looked correct.
    #
    # ActionPolicy::AuthorizationContextMissing carries no result at all; in practice it never
    # reaches here, since require_authentication redirects before any policy runs, but it is routed
    # through the same handler and falls to the redirect branch rather than raising a second time.
    def deny_access(exception)
      if exception.respond_to?(:result) && exception.result.all_details[:not_found]
        raise ActiveRecord::RecordNotFound
      else
        redirect_to root_path, alert: "You are not allowed to do that.", status: :see_other
      end
    end
end
