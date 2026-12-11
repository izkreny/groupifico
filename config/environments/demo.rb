# WHY: required rather than copied, so demo keeps every production setting, generic error pages included, and a later production change reaches it without a second edit; only what has to differ is overridden below.
require_relative "production"

Rails.application.configure do
  config.hosts = %w[ demo.groupifico.com ]
  config.action_mailer.default_url_options = { host: "demo.groupifico.com" }

  # WHY: on the storage volume so caught mail survives a redeploy, and through Mailbin's own accessor, never `config.action_mailer.mailbin_settings`, which Action Mailer would apply before Mailbin's engine defines it, failing boot as `config/application.rb` explains for MailPace.
  Mailbin.storage_location = Rails.root.join("storage/mailbin")
  config.action_mailer.delivery_method = :mailbin
  config.action_mailer.interceptors = %w[ SampleAddressesInterceptor ]

  config.x.file_feedback = false

  # WHY: a header rather than a `robots.txt` rule, which stays open, because a crawler kept out there never fetches the page that says not to index it; merged so Rails' own default headers stay.
  config.action_dispatch.default_headers = config.action_dispatch.default_headers.merge("x-robots-tag" => "noindex, nofollow")
  config.public_file_server.headers = config.public_file_server.headers.merge("x-robots-tag" => "noindex, nofollow")

  config.x.demo_banner = true
end
