# WHY: required rather than copied, so demo keeps every production setting, generic error pages included, and a later production change reaches it without a second edit; only what has to differ is overridden below.
require_relative "production"

Rails.application.configure do
  config.hosts = %w[ demo.groupifico.com ]
  config.action_mailer.default_url_options = { host: "demo.groupifico.com" }

  config.x.file_feedback = false
end
