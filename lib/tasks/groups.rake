namespace :groups do
  desc %(Check a group import file on standard input against its schema, writing nothing; in production: kamal app exec -d production --interactive --reuse "bin/rails groups:check" < group.json)
  task check: :environment do
    file = Group::ImportFile.new($stdin.read)

    if file.valid?
      puts "Valid."
    else
      file.errors.each { puts it }
      abort "Not valid: fix the errors above and check it again."
    end
  end

  desc %(Create a group with its members from an import file on standard input, mailing nobody; in production: kamal app exec -d production --interactive --reuse "bin/rails groups:import" < group.json)
  task import: :environment do
    import = Group::Import.new($stdin.read)

    if import.save
      count = import.group.members.count
      puts "Imported #{import.group.name} with #{count} #{"member".pluralize(count)}."
    else
      import.errors.each { puts it }
      abort "Nothing was imported: fix the errors above and run it again."
    end
  end
end
