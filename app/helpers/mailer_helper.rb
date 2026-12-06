module MailerHelper
  # WHY: inline rather than in the layout's style block, so a client that drops the block still draws the button; the colours are the light organic theme's primary pair as literal hex, because mail clients read no CSS custom properties, and its spec fails when the theme moves without them.
  MAIL_BUTTON_STYLE = "display: inline-block; background-color: #8c491a; color: #f9f4ed; padding: 12px 24px; border-radius: 14px; font-weight: 600; text-decoration: none"

  def mail_button_to(name, url)
    tag.p link_to(name, url, style: MAIL_BUTTON_STYLE), style: "text-align: center"
  end
end
