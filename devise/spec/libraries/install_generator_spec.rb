# frozen_string_literal: true

require "rails_helper"
require "rails/generators"
require "generators/alchemy/devise/install/install_generator"

RSpec.describe Alchemy::Devise::Generators::InstallGenerator do
  describe "#mention_mailer_host" do
    it "tells to configure the host for links in mails" do
      expect { described_class.new.mention_mailer_host }
        .to output(/config\.action_mailer\.default_url_options/).to_stdout
    end
  end
end
