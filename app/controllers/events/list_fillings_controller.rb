# Filling an empty list from the roster's "Request response from all active members": a place held for every active member and each one's response requested, through `Event#fill_list`, the form's own path, so both land or neither does. It is the registering row, so it checks `RegistrationPolicy#create?` against a registration with no member on it, exactly as the roster does before drawing the button.
class Events::ListFillingsController < ApplicationController
  include EventScoped
  include ResponseRequestNotice

  def create
    authorize! Registration.new(event: @event), to: :create?

    @event.list_filling = "request"
    email = email_requested?
    redirect_to group_event_path(@group, @event), **requested_flash(@event.fill_list(by: Current.member, email:), email:)
  end
end
