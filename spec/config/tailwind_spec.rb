require "rails_helper"
require "open3"

RSpec.describe "app/assets/tailwind/application.css" do
  # WHY: the image ships without `spec/`, and `docs/` names some of these classes in old plans, so either folder left in would keep this green while the app itself never spells a name out.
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
end
