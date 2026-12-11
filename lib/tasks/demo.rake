namespace :demo do
  # WHY: one task rather than two commands, because a Kamal alias is a single Kamal command line, and a `&&` inside `app exec` would run its second half on the server's own shell. `db:seed:replant` refuses production through `db:check_protected_environments`.
  desc "Replace every record with the sample data and empty the caught mail"
  task reseed: %w[ db:seed:replant environment ] do
    Mailbin.destroy_all
  end
end
