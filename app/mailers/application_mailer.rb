class ApplicationMailer < ActionMailer::Base
  default from: "Chorifico <hello@chorifico.com>"
  layout "mailer"
  helper MailerHelper
end
