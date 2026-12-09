require "rails_helper"
require "open3"

RSpec.describe ".kamal/hooks/post-deploy", type: :script do
  # WHY: GHI-614 AC6.
  it "re-keys the members in the running container once the deploy is done" do
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "bin"))
      File.write(File.join(dir, "bin/kamal"), "#!/bin/sh\nprintf 'kamal'; printf ' [%s]' \"$@\"; echo\n")
      File.chmod(0o755, File.join(dir, "bin/kamal"))

      output, = Open3.capture2(Rails.root.join(".kamal/hooks/post-deploy").to_s, chdir: dir)

      expect(output).to eq "kamal [app] [exec] [--reuse] [bin/rails members:rekey]\n"
    end
  end
end
