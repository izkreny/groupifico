require "rails_helper"
require "open3"

RSpec.describe ".kamal/hooks/post-deploy" do
  # WHY: GHI-614 AC6.
  it "re-keys the members in the running container once the deploy is done" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "bin"))
      File.write(File.join(dir, "bin/kamal"), "#!/bin/sh\nprintf 'kamal'; printf ' [%s]' \"$@\"; echo\n")
      File.chmod(0o755, File.join(dir, "bin/kamal"))

      output, = Open3.capture2({ "KAMAL_DESTINATION" => nil }, Rails.root.join(".kamal/hooks/post-deploy").to_s, chdir: dir)

      expect(output).to eq "kamal [app] [exec] [--reuse] [bin/rails members:rekey]\n"
    end
  end

  # WHY: GHI-668 AC5.
  it "re-keys the members in the container of the destination being deployed" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "bin"))
      File.write(File.join(dir, "bin/kamal"), "#!/bin/sh\nprintf 'kamal'; printf ' [%s]' \"$@\"; echo\n")
      File.chmod(0o755, File.join(dir, "bin/kamal"))

      output, = Open3.capture2({ "KAMAL_DESTINATION" => "production" }, Rails.root.join(".kamal/hooks/post-deploy").to_s, chdir: dir)

      expect(output).to eq "kamal [app] [exec] [-d] [production] [--reuse] [bin/rails members:rekey]\n"
    end
  end
end
