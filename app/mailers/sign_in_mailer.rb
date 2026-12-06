class SignInMailer < ApplicationMailer
  # The token is minted here rather than by the caller so that `deliver_later` serialises a `User`
  # global id into the job payload instead of the raw token. A minted token passed as an argument
  # would be written into `solid_queue_jobs.arguments`, which is the kind of datastore the row's
  # digest column exists to keep it out of. It also starts the fifteen minutes when the mail is
  # actually built rather than when the request came in.
  def link(user, return_to: nil)
    @user        = user
    @token       = SignInToken.mint(user)
    @return_to   = return_to
    @group_names = group_names_for(user, return_to)

    mail subject: "Your sign-in link for #{@group_names}", to: user.email
  end

  private
    # WHY: the brand of the mailer's own host rather than `Current.brand`, which a job never sets, so the fallback names the brand the links and the sender name; #221 makes it follow the domain the person arrived through.
    def group_names_for(user, return_to)
      if (group = group_returned_to(user, return_to))
        group.name
      elsif (names = user.members.active.longest_first.includes(:group).map { it.group.name }).any?
        list_group_names(names)
      else
        Brand.new(default_url_options[:host]).name
      end
    end

    # WHY: `return_to` comes from a public form, so only the two pages that name a group are read, an invitation only for a group the person holds a membership in, and anything else, an unroutable path or a malformed value included, gives no group rather than stopping the mail.
    def group_returned_to(user, return_to)
      return if return_to.blank?

      uri   = URI.parse(return_to)
      route = Rails.application.routes.recognize_path(uri.path)

      case route.values_at(:controller, :action)
      in [ "join_requests", "new" ] then JoinLink.find_by_token(Rack::Utils.parse_query(uri.query)["token"])&.group
      in [ "groups/invitations", "show" ] then user.groups.find_by(id: route[:group_id])
      else nil
      end
    rescue URI::InvalidURIError, ActionController::RoutingError, Rack::BadRequest
      nil
    end

    # WHY: not `to_sentence`, which names every group; a subject and a button have room for two.
    def list_group_names(names)
      case names
      in [ only ] then only
      in [ first, second ] then "#{first} and #{second}"
      in [ first, second, * ] then "#{first}, #{second}, ..."
      end
    end
end
