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

  # WHY: GHI-419 AC7 and N8.
  it "deploys demo under its own service, image, volume and host" do
    config = load_config("demo")

    expect([ config.service, config.image, config.volume_args, config.proxy.hosts ]).to eq [ "groupifico-demo", "izkreny/groupifico-demo", [ "--volume", "groupifico_demo_storage:/rails/storage" ], %w[ demo.groupifico.com ] ]
  end

  # WHY: GHI-419 AC1, the first boot seeding before Puma answers.
  it "runs demo as the demo environment and gives its first boot time to seed" do
    config = load_config("demo")

    expect([ config.role(:web).env("server.invalid").clear["RAILS_ENV"], config.deploy_timeout ]).to eq [ "demo", 120 ]
  end

  # WHY: GHI-419 AC5, Mailbin's assets in the precompile of an image that builds as production.
  it "builds demo's image with the demo gems in its precompile" do
    expect(load_config("demo").builder.args).to eq("RAILS_GROUPS" => "demo")
  end

  it "builds production's image with no build argument" do
    expect(load_config("production").builder.args).to eq({})
  end

  # WHY: GHI-419 AC7.
  it "gives demo no accessory, so it never reaches production's backup" do
    expect(load_config("demo").accessories).to be_empty
  end

  # WHY: GHI-419 AC4 and AC13.
  it "reseeds demo through one alias" do
    expect(load_config("demo").aliases["reseed"].command).to eq 'app exec --reuse "bin/rails demo:reseed"'
  end
end
