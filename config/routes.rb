Rails.application.routes.draw do
  resource :session, only: %i[ new create destroy ]
  # The emailed link is a GET that renders and a POST that redeems, and they are separate actions
  # on their own resource because a mail scanner following the link must reach one that cannot
  # sign anybody in. The token rides the query string, never a path segment, since `filtered_path`
  # filters only the query string - both decisions are ADR 0004's.
  resource :sign_in, only: %i[ show create ]
  # Two singular resources mirroring the sign-in pair, and split for the same reason: requesting a
  # link and redeeming one are different actions with different guards. `resource :sign_up` is the
  # counterpart of `resource :session`, and `resource :sign_up_confirmation` of `resource :sign_in`.
  # WHY: nobody who is not signed in may create a group in production until the owner opens sign-up; the controllers, views and mailer stay, so reopening it is deleting this guard - #422. Demo draws it too, since its mail lands in the public mailbox rather than anybody's inbox.
  if Rails.env.local? || Rails.env.demo?
    resource :sign_up, only: %i[ new create ]
    resource :sign_up_confirmation, only: %i[ show create ]
  end
  # WHY: a group's join link opens here, carrying its token in the query string for the reason `resource :sign_in` gives; `path: "join"` because the URL is pasted into a group chat for people to read. `create` is the signed-in visitor's "Join the {group name}" button, which adds them as an active member.
  resource :join_request, only: %i[ new create ], path: "join" do
    # WHY: a visitor who is not signed in asks here for a sign-in link that brings them back to the join page; its own resource because `create` on the join request is the signed-in ask itself, and `show` is the check-your-inbox page `create` redirects to so a reload never resubmits.
    resource :sign_in_link, only: %i[ show create ], module: :join_requests
  end
  # An address exists only as a detail of the group or event that points at it: both build one
  # through `accepts_nested_attributes_for :address`, and `EventsController` picks an existing one
  # out of `group.addresses`. So there is nothing to create standalone - an address pointed at by
  # nothing appears in no picker and is reachable by nobody, its own author included - and nothing
  # to destroy, since every address a member can reach is held by an ON DELETE RESTRICT reference.
  # What is left is reading them and correcting them. Settled on #172. Settled on #187: the reuse
  # the event form offers is scoped to a single group, and no catalogue spans groups. No list either:
  # a place is reached from the group or event that uses it, and nothing draws one - #255.
  resources :addresses, only: %i[ show edit update ]

  # No `new` and no `create`: signing up and being added to a group are the two ways to become a user, and neither of them is a signed-in visitor requesting a second account. Editing the account is Edit profile's, which one Save writes through the profile, so the account keeps only its deletion and its retired screens redirect there. The profile has no screen of its own to read, so its GET redirects too: it was the Me screen's URL, which old links and bookmarks still name, and without JavaScript a refused save leaves it in the address bar, where Enter sends a GET that would otherwise answer 404. `as: nil` so a retired path mints no `user_edit_path` helper for anything to link to.
  resource :user, only: %i[ destroy ] do
    resource :profile, controller: "user_profiles", only: %i[ edit update ]
  end
  get "user", to: redirect("/user/profile/edit"), as: nil
  get "user/edit", to: redirect("/user/profile/edit"), as: nil
  get "user/profile", to: redirect("/user/profile/edit"), as: nil
  resources :feedbacks, only: %i[ new create show ]
  resolve("User")        { [ :user         ] }
  resolve("UserProfile") { [ :user_profile ] }


  resources :groups do
    # WHY: no `edit` or `update`, because a member's roles change on their Roles tab and a status on their history, so nothing is left for a member form to edit.
    resources :members, except: %i[ edit update ] do
      # WHY: resending an invited member's invitation, a singular resource of the member's because they have one invitation, and `create` because each press sends it again.
      resource :invitation, only: :create, module: :members
      # WHY: no `index` or `show`, because the member's own page draws the history, and a change has nothing to show beyond its row there.
      resources :status_changes, only: %i[ new create edit update destroy ], module: :members
      # WHY: a member holds one set of roles, so a singular resource; the member page's Roles tab draws them and opens their form here.
      resource :roles, only: %i[ edit update ], module: :members
    end
    # WHY: one link per group, so a singular resource: `create` turns it on or regenerates it, `destroy` turns it off.
    resource :join_link, only: %i[ create destroy ], module: :groups
    # WHY: the invitee's own invitation, one per group, so a singular resource naming the group rather than a token, because an invitation must reach the join page while the join link is off: `show` is that page, `update` is Join and `destroy` is Decline.
    resource :invitation, only: %i[ show update destroy ], module: :groups
    resources :events do
      get "duplicate", on: :member
      # The writes a roster row makes. Reading who is registered is the event's own screen rather
      # than a list of its own, and answering on somebody's behalf is a row on it, so `index`,
      # `show` and `edit` have nowhere to be. Requesting a response from a held place is a resource of its own because it is the registering row, which `update` is not.
      resources :registrations, only: :update do
        resource :response_request, only: :create, module: :registrations
      end
      # WHY: requesting from the whole list at once is a resource of the event's: `create` requests a response from every active
      # member holding a place, and adds nobody to the list.
      resource :response_request, only: :create, module: :events
      # WHY: reserving for everyone off the list at once is a resource of the event's for the same reason: `create` holds a place for each and requests nothing.
      resource :reservation, only: :create, module: :events
      # WHY: filling an empty list from the roster is the form's "Request response from all active members" pressed after the save, so it is a resource of the event's named for the form's `list_filling`: `create` holds a place for every active member and requests each response.
      resource :list_filling, only: :create, module: :events
      # WHY: the order the list is drawn in is a setting the reader changes rather than a record, so it is one singular resource with `update` alone.
      resource :roster_order, only: :update, module: :events
    end
  end

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # The icon browser the `rails_icons` generator would mount unconditionally. It lists every synced glyph and answers to anyone, so it is development-only here.
  mount RailsIcons::Engine, at: "/rails_icons" if Rails.env.development?

  # Every email the app sent, caught rather than delivered. Demo's is public, which is fine because it only ever holds sample addresses.
  mount Mailbin::Engine, at: "/mailbin" if Rails.env.development? || Rails.env.demo?

  # Every shared partial on one page, drawn from sample records rather than anybody's data, so it is a developer's page and nobody else's. Test as well, because `spec/styleguide` drives it in a browser.
  #
  # The session beside it is the member switcher, signing in as one of the styleguide group's members so the page draws what their policies allow.
  if Rails.env.local?
    resource :styleguide, only: :show do
      resource :session, only: :create, module: :styleguides
    end
  end

  # The element picker's store, answering only where `config.x.picks_file` is set; see `PicksController`. Test as well, so its specs reach it.
  resources :picks, only: %i[ index create ] if Rails.env.local?

  # Defines the root path route ("/")
  root "groups#index"
end
