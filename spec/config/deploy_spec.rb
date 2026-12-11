require "rails_helper"
require "kamal"

RSpec.describe "config/deploy.yml" do
  around do |example|
    original = { "KAMAL_SERVER" => ENV.fetch("KAMAL_SERVER", nil), "KAMAL_DESTINATION" => ENV.fetch("KAMAL_DESTINATION", nil) }
    ENV["KAMAL_SERVER"] = "server.invalid"
    example.run
    original.each { |name, value| ENV[name] = value }
  end

  def load_config(destination)
    Kamal::Configuration.create_from(config_file: Rails.root.join("config/deploy.yml"), destination: destination, version: "0123abc")
  end

  # WHY: GHI-668 AC1.
  it "refuses a command that names no destination" do
    expect { load_config(nil) }.to raise_error(ArgumentError, "You must specify a destination")
  end

  # WHY: GHI-668 AC2.
  it "deploys production onto the same volume and hosts under a container named for the destination" do
    config = load_config("production")

    expect(config.service).to eq "groupifico"
    expect(config.volume_args).to eq [ "--volume", "groupifico_storage:/rails/storage" ]
    expect(config.proxy.hosts).to eq %w[ chorifico.com www.chorifico.com groupifico.com www.groupifico.com ]
    expect(config.role(:web).container_prefix).to eq "groupifico-web-production"
  end

  # WHY: GHI-668 N5.
  it "leaves the accessories out of the base file every destination merges over" do
    expect(Kamal::Configuration.load_raw_config(config_file: Rails.root.join("config/deploy.yml"))).not_to have_key(:accessories)
  end

  # WHY: GHI-668 AC2.
  it "keeps production's litestream accessory under its destination-free name" do
    expect(load_config("production").accessories.map(&:service_name)).to eq [ "groupifico-litestream" ]
  end
end
