# frozen_string_literal: true

require "alchemy/tasks/unsafe_urls"

namespace :alchemy do
  namespace :urls do
    desc "Report stored urls that use a scheme not allowed by Alchemy.config.allowed_url_schemes"
    task report_unsafe: :environment do
      rows = Alchemy::Tasks::UnsafeUrls.report

      if rows.any?
        puts "\n  Stored urls with a disallowed scheme"
        puts "  -----------------------------------"
        puts "\n"
        rows.each do |row|
          puts "  #{row["type"]} ##{row["id"]} (#{row["attribute"]}): #{row["url"]}"
        end
        puts "\n  = #{rows.length} record(s) found."
        puts "  These urls are not rendered as links anymore. Please review and update them.\n\n"
      else
        puts "\n  > No urls with a disallowed scheme found!\n\n"
      end
    end
  end
end
