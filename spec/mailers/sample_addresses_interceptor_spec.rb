require "rails_helper"

RSpec.describe SampleAddressesInterceptor do
  def intercept(**recipients)
    Mail.new(from: "hello@chorifico.com", subject: "Hi", **recipients).tap { described_class.delivering_email(it) }
  end

  it "keeps the sample addresses and drops every other recipient" do
    message = intercept(to: %w[ ana@example.com visitor@gmail.com ], cc: "Ivo@Example.com", bcc: "boss@company.hr")

    expect([ message.to, message.cc, message.bcc ]).to eq [ %w[ ana@example.com ], %w[ Ivo@Example.com ], [] ]
  end

  it "drops an address on a domain that merely ends in example.com" do
    expect(intercept(to: %w[ ana@example.com eve@notexample.com ]).to).to eq %w[ ana@example.com ]
  end

  it "stops the delivery when no sample address is left" do
    expect(intercept(to: "visitor@gmail.com").perform_deliveries).to be false
  end

  it "delivers when a sample address is left" do
    expect(intercept(to: %w[ visitor@gmail.com ana@example.com ]).perform_deliveries).to be true
  end
end
