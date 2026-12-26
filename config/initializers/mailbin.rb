# WHY: Mailbin serves an email's HTML into its message page's iframe unchanged, so a link in an email, a sign-in link above all, opened inside the mailbox, and an email that sets dark text but no ground of its own drew it on the dark theme's page. The email's head gains a base target, which sends every link to a new tab, and a white light-scheme ground, as a mail client draws it; a plain-text email keeps the browser's own colours, which follow the page's theme. Mailbin is loaded only in development and demo.
if defined?(Mailbin)
  Rails.application.config.to_prepare do
    # WHY: Mailbin's controllers inherit `ActionController::Base` and see only the engine's helpers, so the demo banner its layout override draws would reach the icons gem's own `icon`, which knows none of the app's meanings.
    Mailbin::ApplicationController.helper IconsHelper

    Mailbin::MessagesController.after_action only: :show, if: -> { params[:part] == "text/html" } do
      response.body = response.body.sub(/<head[^>]*>/i) { %(#{it}<base target="_blank"><style>:root { color-scheme: light; background: #fff; }</style>) }
    end
  end
end
