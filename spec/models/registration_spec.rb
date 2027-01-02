require 'rails_helper'

RSpec.describe Registration, type: :model do
  describe "(associations)" do
    it { is_expected.to belong_to(:member) }
    it { is_expected.to belong_to(:event) }
  end

  describe "(enums)" do
    # WHY: GHI-729 AC1. Written out, so the answers people gave keep the integers they are stored under.
    it { is_expected.to define_enum_for(:answer).with_values(unanswered: 0, yes: 2, maybe: 3, no: 4).with_default(:unanswered).validating }
  end

  # The invariant that closes the write the screen's own guard could only hide. It is on the model
  # rather than in `RegistrationPolicy` for the reason `docs/AUTHORIZATION.md` gives for the
  # last-active-owner guard: the tables decide who may act, and "this event is concluded" says nothing
  # about the actor.
  describe "(answering a concluded or canceled event)" do
    it "refuses an answer to an event somebody has concluded" do
      registration = create(:registration, answer: :unanswered, event: create(:event, status: :concluded))

      expect(registration.update(answer: :yes)).to be false
      expect(registration.errors[:base]).to include "This event is concluded or canceled, so it no longer takes replies."
    end

    it "refuses an answer to an event that has been called off" do
      registration = create(:registration, answer: :unanswered, event: create(:event, status: :canceled))

      expect(registration.update(answer: :yes)).to be false
    end

    # The case the owner wanted: an event that has ended and that nobody concluded still takes
    # an answer, because the roster is what it is for.
    it "allows an answer to an event that has merely ended" do
      event = create(:event, status: :confirmed, starts_at: 9.days.ago, ends_at: 9.days.ago + 2.hours)
      registration = create(:registration, answer: :unanswered, event:)

      expect(registration.update(answer: :yes)).to be true
    end

    # Correcting a roster after the fact is the business of whoever fills it, so only an answer is refused.
    it "takes a new registration on a concluded event" do
      expect(build(:registration, event: create(:event, status: :concluded))).to be_valid
    end
  end

  # After the end, whether somebody went is a yes or a no, so `maybe` is the one answer an ended event no longer takes.
  describe "(answering maybe after the event)" do
    it "refuses maybe to an event that has ended" do
      event = create(:event, status: :confirmed, starts_at: 9.days.ago, ends_at: 9.days.ago + 2.hours)
      registration = create(:registration, answer: :unanswered, event:)

      expect(registration.update(answer: :maybe)).to be false
      expect(registration.errors[:base]).to eq [ "This event has ended, so it is a yes or a no." ]
    end

    it "takes maybe until the event ends" do
      event = create(:event, status: :confirmed, starts_at: 1.hour.ago, ends_at: 1.hour.from_now)
      registration = create(:registration, answer: :unanswered, event:)

      expect(registration.update(answer: :maybe)).to be true
    end

    # One reason is enough: an event somebody concluded takes no answer at all, so naming maybe beside that would describe a choice the member does not have.
    it "gives only the concluded reason on a concluded event that has ended" do
      event = create(:event, status: :concluded, starts_at: 9.days.ago, ends_at: 9.days.ago + 2.hours)
      registration = create(:registration, answer: :unanswered, event:)

      registration.update(answer: :maybe)

      expect(registration.errors[:base]).to eq [ "This event is concluded or canceled, so it no longer takes replies." ]
    end
  end

  # WHY: GHI-729 AC5. `unanswered` is the starting value alone, whoever writes it.
  describe "(setting an answer to unanswered)" do
    it "refuses to take an answer back" do
      registration = create(:registration, answer: :yes, event: create(:event, status: :confirmed))

      expect(registration.update(answer: :unanswered)).to be false
      expect(registration.errors[:base]).to eq [ "An answer can't be set to unanswered." ]
    end

    it "refuses it on a registration that is still unanswered" do
      registration = create(:registration, answer: :unanswered)

      expect(registration.update(answer: :unanswered)).to be false
    end

    it "leaves an unanswered registration open to every other write" do
      registration = described_class.find(create(:registration, answer: :unanswered).id)

      expect(registration.update(answer_requested_at: Time.current)).to be true
    end
  end

  describe "#answered?" do
    # The three answers are written out rather than read from `Registration::ANSWERS`, which is
    # the constant the method reads: an example iterating it agrees with whatever it holds.
    it "answers true for each of the three answers" do
      expect(build(:registration, answer: :yes)).to be_answered
      expect(build(:registration, answer: :maybe)).to be_answered
      expect(build(:registration, answer: :no)).to be_answered
    end

    it "answers false while the registration is unanswered" do
      expect(build(:registration, answer: :unanswered)).not_to be_answered
    end
  end

  # WHY: GHI-729 AC3 and AC4. A yes or a no settles it, and whether a request was sent has no part in it.
  describe "#response_due?" do
    it "is due on an unanswered registration and a maybe before the event ends, asked or not" do
      freeze_time do
        ahead = build(:event, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)

        expect(build(:registration, event: ahead, answer: :unanswered)).to be_response_due
        expect(build(:registration, event: ahead, answer: :unanswered, answer_requested_at: 1.day.ago)).to be_response_due
        expect(build(:registration, event: ahead, answer: :maybe)).to be_response_due
      end
    end

    it "is due on neither a yes nor a no before the event ends" do
      freeze_time do
        ahead = build(:event, starts_at: 1.hour.from_now, ends_at: 2.hours.from_now)

        expect(build(:registration, event: ahead, answer: :yes)).not_to be_response_due
        expect(build(:registration, event: ahead, answer: :no)).not_to be_response_due
      end
    end

    it "is due on an unanswered registration and a maybe once the event has ended" do
      freeze_time do
        over = build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)

        expect(build(:registration, event: over, answer: :unanswered)).to be_response_due
        expect(build(:registration, event: over, answer: :maybe)).to be_response_due
      end
    end

    it "is due on neither a yes nor a no once the event has ended" do
      freeze_time do
        over = build(:event, starts_at: 2.hours.ago, ends_at: 1.hour.ago)

        expect(build(:registration, event: over, answer: :yes)).not_to be_response_due
        expect(build(:registration, event: over, answer: :no)).not_to be_response_due
      end
    end

    it "is due on nobody once the event is concluded or canceled" do
      expect(build(:registration, event: build(:event, status: :concluded), answer: :unanswered)).not_to be_response_due
      expect(build(:registration, event: build(:event, status: :canceled), answer: :maybe)).not_to be_response_due
    end
  end

  describe "#request_response" do
    it "requests a response from a member never asked, whose answer stays unanswered" do
      registration = create(:registration, answer: :unanswered)

      expect(registration.request_response).to be true
      expect(registration.reload).to have_attributes(answer: "unanswered", answer_requested_at: be_present)
    end

    # WHY: GHI-726 AC1. A request without the email is a request too.
    it "records when the request was sent, with the email or without" do
      emailed = create(:registration, answer: :unanswered)
      unmailed = create(:registration, answer: :unanswered)

      travel_to(Time.zone.parse("2026-11-10 09:00")) { emailed.request_response }
      travel_to(Time.zone.parse("2026-11-11 10:30")) { unmailed.request_response(email: false) }

      expect([ emailed.reload.answer_requested_at, unmailed.reload.answer_requested_at ]).to eq [ Time.zone.parse("2026-11-10 09:00"), Time.zone.parse("2026-11-11 10:30") ]
    end

    it "leaves a requested or answered registration as it was" do
      requested = create(:registration, answer: :unanswered, answer_requested_at: Time.zone.parse("2026-11-10 09:00"))
      answered = create(:registration, event: create(:event, status: :confirmed), answer: :yes)

      expect([ requested.request_response, answered.request_response ]).to eq [ false, false ]
      expect([ requested.reload.answer_requested_at, answered.reload.answer_requested_at ]).to eq [ Time.zone.parse("2026-11-10 09:00"), nil ]
    end

    it "requests nothing from a paused or inactive member" do
      paused = create(:registration, member: create(:member, :paused), answer: :unanswered)
      gone = create(:registration, member: create(:member, :inactive), answer: :unanswered)

      expect([ paused.request_response, gone.request_response ]).to eq [ false, false ]
      expect([ paused.reload.answer_requested_at, gone.reload.answer_requested_at ]).to eq [ nil, nil ]
    end

    it "requests nothing on a concluded or canceled event, and emails nobody" do
      concluded = create(:registration, event: create(:event, status: :concluded), answer: :unanswered)
      canceled = create(:registration, event: create(:event, status: :canceled), answer: :unanswered)

      expect { concluded.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { canceled.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect([ concluded.reload.answer_requested_at, canceled.reload.answer_requested_at ]).to eq [ nil, nil ]
    end

    it "emails the member, naming who asked" do
      registration = create(:registration, answer: :unanswered)
      asker = create(:member, group: registration.event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))

      expect { registration.request_response(by: asker) }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ registration ]).once
    end

    # WHY: GHI-642 AC3.
    it "emails nobody when told not to email" do
      registration = create(:registration, answer: :unanswered)

      expect { registration.request_response(email: false) }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end

    # WHY: the job outlives the request, and the asker's membership can be deleted before the queue reaches it.
    it "still emails the member, naming who asked, once the asker's membership is gone" do
      registration = create(:registration, answer: :unanswered)
      asker = create(:member, group: registration.event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
      registration.request_response(by: asker)

      asker.destroy!
      perform_enqueued_jobs

      expect(ActionMailer::Base.deliveries.sole.text_part.decoded).to include("Carla Duke is asking")
    end

    it "emails nobody whose response was already requested or who already answered" do
      requested = create(:registration, answer: :unanswered, answer_requested_at: 1.day.ago)
      answered = create(:registration, event: create(:event, status: :confirmed), answer: :yes)

      expect { requested.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { answered.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end

    it "emails no paused or inactive member" do
      paused = create(:registration, member: create(:member, :paused), answer: :unanswered)
      gone = create(:registration, member: create(:member, :inactive), answer: :unanswered)

      expect { paused.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { gone.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end

    it "requests nothing from an invited member, and emails them nothing" do
      invited = create(:registration, member: create(:member, :invited), answer: :unanswered)

      expect { invited.request_response }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect(invited.reload.answer_requested_at).to be_nil
    end

    it "emails nobody when the transaction it ran in rolls back" do
      registration = create(:registration, answer: :unanswered)

      expect {
        described_class.transaction do
          registration.request_response
          raise ActiveRecord::Rollback
        end
      }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end
  end

  describe "#request_response_again" do
    # WHY: GHI-726 AC2, the roster's dialog states `answer_requested_at` as the last request, so asking again has to move it.
    it "emails the member again, naming who asked, and records the new request's time, leaving the answer unanswered" do
      registration = create(:registration, answer: :unanswered, answer_requested_at: Time.zone.parse("2026-11-10 09:00"))
      asker = create(:member, group: registration.event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))

      travel_to Time.zone.parse("2026-11-12 14:05") do
        expect { registration.request_response_again(by: asker) }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ registration ]).once
      end

      expect(registration.reload).to have_attributes(answer: "unanswered", answer_requested_at: Time.zone.parse("2026-11-12 14:05"))
    end

    it "asks nobody who was never asked or who already answered" do
      unasked = create(:registration, answer: :unanswered)
      answered = create(:registration, event: create(:event, status: :confirmed), answer: :yes, answer_requested_at: Time.zone.parse("2026-11-10 09:00"))

      expect { unasked.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { answered.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect([ unasked.reload.answer_requested_at, answered.reload.answer_requested_at ]).to eq [ nil, Time.zone.parse("2026-11-10 09:00") ]
    end

    it "asks no paused or inactive member again" do
      paused = create(:registration, member: create(:member, :paused), answer: :unanswered, answer_requested_at: 1.day.ago)
      gone = create(:registration, member: create(:member, :inactive), answer: :unanswered, answer_requested_at: 1.day.ago)

      expect { paused.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { gone.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end

    it "asks nobody again on a concluded or canceled event, and leaves the last request's time as it was" do
      concluded = create(:registration, event: create(:event, status: :concluded), answer: :unanswered, answer_requested_at: Time.zone.parse("2026-11-10 09:00"))
      canceled = create(:registration, event: create(:event, status: :canceled), answer: :unanswered, answer_requested_at: 1.day.ago)

      expect { concluded.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect { canceled.request_response_again }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      expect(concluded.reload.answer_requested_at).to eq Time.zone.parse("2026-11-10 09:00")
    end

    it "emails nobody when the transaction it ran in rolls back" do
      registration = create(:registration, answer: :unanswered, answer_requested_at: 1.day.ago)

      expect {
        described_class.transaction do
          registration.request_response_again
          raise ActiveRecord::Rollback
        end
      }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
    end
  end
end
