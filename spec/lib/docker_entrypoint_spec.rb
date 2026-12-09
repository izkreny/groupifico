require "rails_helper"
require "open3"

RSpec.describe "bin/docker-entrypoint", type: :script do
  # WHY: GHI-614 AC6.
  it "re-keys the members once the database is prepared, before the server starts" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "bin"))
      File.write(File.join(dir, "bin/rails"), "#!/bin/sh\necho \"rails $*\"\n")
      File.chmod(0o755, File.join(dir, "bin/rails"))

      output, = Open3.capture2(Rails.root.join("bin/docker-entrypoint").to_s, "./bin/rails", "server", chdir: dir)

      expect(output.lines).to eq [ "rails db:prepare members:rekey\n", "rails server\n" ]
    end
  end
end
