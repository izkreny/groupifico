# Requesting a response from every active member on the list who is unanswered and was never asked, from the roster's "Request response for every reserved spot". It is the registering row, so it checks `RegistrationPolicy#create?` against a registration with no member on it, exactly as the roster does before drawing the button.
class Events::ResponseRequestsController < ApplicationController
  include EventScoped
  include ResponseRequestNotice

  def create
    authorize! Registration.new(event: @event), to: :create?

    email = email_requested?
    redirect_back_or_to group_event_path(@group, @event), **requested_flash(@event.request_all_responses(by: Current.member, email:), email:)
  end
end
