# frozen_string_literal: true

require "alchemy/upgrader"
require "alchemy/version"

namespace :alchemy do
  desc "Upgrades your app to AlchemyCMS v#{Alchemy::VERSION}."
  task upgrade: [
    "alchemy:upgrade:prepare",
    "alchemy:upgrade:9.0:run"
  ] do
    Alchemy::Upgrader["9.0"].run_migrations
    Alchemy::Upgrader["9.0"].display_todos
  end

  namespace :upgrade do
    desc "Alchemy Upgrader: Prepares the database and updates Alchemys configuration file."
    task prepare: [
      "alchemy:upgrade:database",
      "alchemy:upgrade:config"
    ]

    desc "Alchemy Upgrader: Prepares the database."
    task database: [
      "alchemy:install:migrations"
    ]

    desc "Alchemy Upgrader: Update configuration file."
    task config: [:environment] do
      Alchemy::Upgrader["9.0"].update_config
    end

    namespace "9.0" do
      task "run" => [
        "alchemy:upgrade:9.0:upgrade_menu_positions",
        "alchemy:upgrade:9.0:migrate_ingredient_editor_partials",
        "alchemy:upgrade:9.0:remove_deprecated_columns",
        "alchemy:upgrade:9.0:sanitize_richtext_by_default",
        "alchemy:upgrade:9.0:notify_mailer_host"
      ]

      desc "Replace the position of menu entries with their order in the menu"
      task upgrade_menu_positions: [:environment] do
        Alchemy::Upgrader["9.0"].upgrade_menu_positions
      end

      desc "Migrate ingredient editor partials into editor components"
      task migrate_ingredient_editor_partials: [:environment] do
        Alchemy::Upgrader["9.0"].migrate_ingredient_editor_partials
      end

      desc "Remove deprecated columns from pages and elements"
      task remove_deprecated_columns: [:environment] do
        Alchemy::Upgrader["9.0"].remove_deprecated_columns
      end

      desc "List Richtext ingredients whose output is now sanitized by default"
      task sanitize_richtext_by_default: [:environment] do
        Alchemy::Upgrader["9.0"].sanitize_richtext_by_default
      end

      desc "Notify about the host for links in mails"
      task notify_mailer_host: [:environment] do
        Alchemy::Upgrader["9.0"].notify_mailer_host
      end
    end
  end
end
