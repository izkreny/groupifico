# WHY: Mailbin serves an email's HTML into its message page's iframe unchanged, so a link in an email, a sign-in link above all, opened inside the mailbox; a base target in the email's head sends every link to a new tab instead. Mailbin is loaded only in development and demo.
if defined?(Mailbin)
  Rails.application.config.to_prepare do
    Mailbin::MessagesController.after_action only: :show, if: -> { params[:part] == "text/html" } do
      response.body = response.body.sub(/<head[^>]*>/i) { %(#{it}<base target="_blank">) }
    end
  end
end
