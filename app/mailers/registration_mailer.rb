# WHY: its own mailer rather than a second method on `MemberMailer`, for the reason that one gives: a different subject, a different link and different copy, about one event rather than the group.
class RegistrationMailer < ApplicationMailer
  helper EventsHelper

  # WHY: the link is the event page with no token in it, so it is no credential, as `MemberMailer.invitation`'s is not: a signed-out member is bounced to the ordinary sign-in form, which works for one who has never signed in.
  def response_requested(registration)
    @event = registration.event
    @group = @event.group
    # WHY: the asker arrives as a name in `params` rather than as a member argument, so a job outlives the asker's membership and runs on code from either side of a deploy. A request no member made, such as an import's, still has somebody waiting on the answer: the event's manager, or the group itself when the event has none.
    @asker_name = params[:asker_name] || @event.manager&.full_name || @group.name

    # WHY: after the event the question is attendance, as `EventsHelper#answer_prompt` asks it on the page.
    question = @event.ended? ? "did you go to" : "are you coming to"

    mail subject: "#{@group.name}: #{question} #{@event.name}?", to: registration.member.email
  end
end
