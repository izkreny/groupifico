# Filling an empty list from the roster's "Request response from all active members": a place held for every active member and each one's response requested, through `Event#fill_list`, the form's own path, so both land or neither does. It is the registering row, so it checks `RegistrationPolicy#create?` against a registration with no member on it, exactly as the roster does before drawing the button.
class Events::ListFillingsController < ApplicationController
  include EventScoped

  def create
    authorize! Registration.new(event: @event), to: :create?

    @event.list_filling = "request"
    redirect_to group_event_path(@group, @event), notice: requested_notice(@event.fill_list(by: Current.member))
  end

  private
    def requested_notice(count)
      count.zero? ? "Nobody was left to request a response from." : "#{helpers.pluralize(count, "response")} requested."
    end
end
