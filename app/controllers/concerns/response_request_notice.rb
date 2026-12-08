# What the roster's two request sheets land on, shared by `Events::ListFillingsController` and `Events::ResponseRequestsController`, whose sheets post the same "Ask them by email" switch.
module ResponseRequestNotice
  private
    # WHY: only an explicit "0" skips the email, because the sheet's trigger posts its own form with JavaScript off, and that form carries no `email` at all.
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
