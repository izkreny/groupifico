namespace :groups do
  desc %(Check a group import file on standard input against its schema, writing nothing; in production: kamal app exec --interactive --reuse "bin/rails groups:check" < group.json)
  task check: :environment do
    file = Group::ImportFile.new($stdin.read)

    if file.valid?
      puts "Valid."
    else
      file.errors.each { puts it.message }
      abort "Not valid: fix the errors above and check it again."
    end
  end
end
