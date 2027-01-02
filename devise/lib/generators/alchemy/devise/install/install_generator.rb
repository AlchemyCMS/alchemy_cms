module Alchemy
  module Devise
    module Generators
      class InstallGenerator < Rails::Generators::Base
        desc "Installs Alchemy Devise based authentication into your app."
        source_root File.expand_path("templates", File.dirname(__FILE__))

        def copy_devise_config
          template "devise.rb.tt", "config/initializers/devise.rb"
        end

        def add_migrations
          run "bundle exec rake alchemy_devise:install:migrations"
        end

        def run_migrations
          run "bundle exec rake db:migrate"
        end

        def mention_mailer_host
          say <<~TEXT

            Password reset mails link to the host configured for Action Mailer.
            Please set your host in config/environments/production.rb:

              config.action_mailer.default_url_options = {host: "www.your-site.com", protocol: "https"}

          TEXT
        end
      end
    end
  end
end
