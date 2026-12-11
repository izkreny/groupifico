# What a request sheet lands on, shared by `Events::ListFillingsController` and `Events::ResponseRequestsController` for the roster's two sheets and by `EventsController#create` for the new event form's, which all post the same "Ask them by email" switch.
module ResponseRequestNotice
  private
    def email_requested?
      params[:email] == "1"
    end

    # WHY: a request without email carries the To do tab's address for the manager to share in the group's own chat, the same address for every member asked. The flash cookie carries no markup, so `layouts/_flash` draws the hash's parts.
    def requested_flash(count, email:)
      if count.zero?
        { notice: "Nobody was left to request a response from." }
      elsif email
        { notice: "#{helpers.pluralize(count, "response")} requested." }
      else
        { to_do: { "lead" => "#{helpers.pluralize(count, "response")} requested.", "text" => "Nobody was emailed, so share the To do link instead.", "to_do_url" => group_events_url(@group, scope: "to_do") } }
      end
    end
end
