# Requesting a response from every active member holding a place, from the roster's "Request response for every reserved spot". It is the registering row, so it checks `RegistrationPolicy#create?` against a registration with no member on it, exactly as the roster does before drawing the button.
class Events::ResponseRequestsController < ApplicationController
  include EventScoped

  def create
    authorize! Registration.new(event: @event), to: :create?

    redirect_back_or_to group_event_path(@group, @event), notice: requested_notice(@event.request_all_responses(by: Current.member))
  end

  private
    def requested_notice(count)
      count.zero? ? "Nobody was left to request a response from." : "#{helpers.pluralize(count, "response")} requested."
    end
end
