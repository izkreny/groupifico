# WHY: its own mailer rather than a second method on `MemberMailer`, for the reason that one gives: a different subject, a different link and different copy, about one event rather than the group.
class RegistrationMailer < ApplicationMailer
  helper EventsHelper

  # WHY: the link is the event page with no token in it, so it is no credential, as `MemberMailer.invitation`'s is not: a signed-out member is bounced to the ordinary sign-in form, which works for one who has never signed in.
  def response_requested(registration, asker)
    @event = registration.event
    @group = @event.group
    @asker_name = asker_name(asker)

    # WHY: after the event the question is attendance, as `EventsHelper#answer_prompt` asks it on the page.
    question = @event.ended? ? "did you go to" : "are you coming to"

    mail subject: "#{@group.name}: #{question} #{@event.name}?", to: registration.member.email
  end

  private
    # WHY: a request no member made, such as an import's, still has somebody waiting on the answer: the event's manager, or the group itself when the event has none.
    def asker_name(asker)
      (asker || @event.manager)&.full_name || @group.name
    end
end
