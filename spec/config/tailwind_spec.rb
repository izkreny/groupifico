require "rails_helper"
require "open3"

RSpec.describe "app/assets/tailwind/application.css" do
  # WHY: the specs assert these class names and old plans in `docs/` mention some, so either folder left in would keep this green while the app itself never spells a name out.
  def compile_without_specs_and_docs
    input = <<~CSS
      @import "#{Rails.root.join("app/assets/tailwind/application.css")}";
      @source not "#{Rails.root.join("spec")}";
      @source not "#{Rails.root.join("docs")}";
    CSS
    stylesheet, = Open3.capture3(Tailwindcss::Ruby.executable, "--input", "-", "--output", "-", stdin_data: input, chdir: Rails.root.to_s)
    stylesheet
  end

  # WHY: #721 AC1.
  it "compiles every alert kind's colours from the app's own code" do
    expect(compile_without_specs_and_docs.scan(/^\s*\.(alert-(?:success|info|warning|error)) \{/).flatten.uniq).to contain_exactly "alert-success", "alert-info", "alert-warning", "alert-error"
  end

  # WHY: GHI-722 AC1. No other file writes this class name, so a rule for it means Tailwind read `spec/`. It stays in a string because Tailwind skips Ruby comments, and the button's rule shows that the compile printed one.
  it "compiles no class name that only a spec writes" do
    written_here_only = "mt-[722px]"
    stylesheet, = Open3.capture3(Tailwindcss::Ruby.executable, "--input", "app/assets/tailwind/application.css", "--output", "-", chdir: Rails.root.to_s)

    expect([ "btn", written_here_only ].select { stylesheet.delete("\\").include?(".#{it} {") }).to eq [ "btn" ]
  end
end
