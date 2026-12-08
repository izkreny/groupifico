# What the roster's two request sheets land on, shared by `Events::ListFillingsController` and `Events::ResponseRequestsController`, whose sheets post the same "Ask them by email" switch.
module ResponseRequestNotice
  private
    # WHY: the sheet posts a hidden "0" ahead of the switch's "1" and Rails keeps the last, so "0" arrives alone only with the switch off; with JavaScript off the trigger posts the pair as the switch stands, on. Only that lone "0" skips the email, so a request carrying no `email` at all still sends it.
    def email_requested?
      params[:email] != "0"
    end

    # WHY: a request without email carries the To do tab's address for the manager to share in the group's own chat, the same address for every member asked. The flash cookie carries no markup, so `layouts/_flash` draws the hash's parts.
    def requested_flash(count, email:)
      if count.zero?
        { notice: "Nobody was left to request a response from." }
      elsif email
        { notice: "#{helpers.pluralize(count, "response")} requested." }
      else
        { info: { "lead" => "#{helpers.pluralize(count, "response")} requested.", "text" => "Nobody was emailed, so share the To do link instead.", "to_do_url" => group_events_url(@group, scope: "to_do") } }
      end
    end
end
