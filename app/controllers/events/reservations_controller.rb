# Holding a place for every active member off the list, from the roster's "Reserve a spot for every active member". It requests no response. It is the registering row, so it checks `RegistrationPolicy#create?` against a registration with no member on it, exactly as the roster does before drawing the button.
class Events::ReservationsController < ApplicationController
  include EventScoped

  def create
    authorize! Registration.new(event: @event), to: :create?

    redirect_back_or_to group_event_path(@group, @event), notice: reserved_notice(@event.reserve_all_active_members)
  end

  private
    def reserved_notice(count)
      count.zero? ? "Nobody was left to add." : "#{helpers.pluralize(count, "spot")} reserved."
    end
end
