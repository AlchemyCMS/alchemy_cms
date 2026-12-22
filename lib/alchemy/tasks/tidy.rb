# frozen_string_literal: true

require "alchemy/shell"
require "alchemy/tasks/tidy/elements_without_position"

module Alchemy
  class Tidy
    extend Shell

    # Replaced by page versions in 8.1 and publication timestamps in 8.4
    DEPRECATED_COLUMNS = {
      alchemy_pages: %w[title meta_description meta_keywords],
      alchemy_elements: %w[public]
    }

    class << self
      def update_element_positions
        puts "\n## Updating element positions"
        elements = ElementsWithoutPosition.published.includes(page_version: :page).order(:id).to_a
        if elements.empty?
          log "No published elements without a position found", :skip
          return
        end

        moves = []
        Alchemy::Element.transaction do
          elements.group_by { |element| element.slice(*Alchemy::Element.acts_as_list_options[:scope]) }.each do |list_conditions, list|
            last_position = Alchemy::Element.unscoped.where(list_conditions).maximum(:position).to_i
            moves.concat(list.each.with_index(last_position + 1).to_a)
          end
          moves.group_by(&:last).each do |position, moved|
            Alchemy::Element.unscoped.where(id: moved.map { |element, _| element.id }).update_all(position:)
          end
        end

        moves.each do |element, position|
          log "Moved element ##{element.id} #{element.name} to position #{position} on page " \
            "`#{element.page_version.page.name}` (#{element.page_version.public_on ? "public" : "draft"} version)"
        end
      end

      def remove_orphaned_elements
        puts "\n## Removing orphaned elements"
        elements = Alchemy::Element.unscoped.not_nested
        if elements.any?
          orphaned_elements = elements.select do |element|
            element.page.nil? && element.page_id.present?
          end
          if orphaned_elements.any?
            log "Found #{orphaned_elements.size} orphaned elements"
            destroy_orphaned_records(orphaned_elements, "element")
          else
            log "No orphaned elements found", :skip
          end
        else
          log "No elements found", :skip
        end
      end

      def remove_trashed_elements
        puts "\n## Removing trashed elements"
        elements = ElementsWithoutPosition.trashed
        if elements.any?
          log "Destroying #{elements.size} trashed elements"
          nested_elements, parent_elements = elements.partition(&:parent_element_id)
          (nested_elements + parent_elements).each do |element|
            element.destroy
            print "."
          end
          puts "\n"
          log "Done", :message
        else
          log "No trashed elements found", :skip
        end
        list_published_elements_without_position
      end

      def remove_duplicate_legacy_urls
        puts "\n## Removing duplicate legacy URLs"
        keep_ids = Alchemy::LegacyPageUrl
          .group(:page_id, :urlname)
          .pluck(Arel.sql("MAX(id)"))
        count = Alchemy::LegacyPageUrl
          .where.not(id: keep_ids)
          .delete_all
        log "Deleted #{count} duplicate legacy URLs"
      end

      def remove_legacy_essence_tables
        puts "\n## Removing legacy essence tables"
        matching_tables = ActiveRecord::Base.connection.tables.select do |table|
          table.start_with?("alchemy_essence_")
        end
        if matching_tables.length.zero?
          log "No legacy essence tables found", :skip
          nil
        else
          matching_tables.each do |table|
            ActiveRecord::Base.connection.drop_table(table, if_exists: true)
            print "."
          end
          puts "\n"
          log "Deleted #{matching_tables.length} legacy essence tables"
        end
      end

      def remove_deprecated_columns
        puts "\n## Removing deprecated columns"
        connection = ActiveRecord::Base.connection
        existing_columns = DEPRECATED_COLUMNS.flat_map do |table, columns|
          columns.select { |column| connection.column_exists?(table, column) }.map { [table, _1] }
        end
        if existing_columns.empty?
          log "No deprecated columns found", :skip
        else
          existing_columns.each do |table, column|
            connection.remove_column(table, column)
            print "."
          end
          puts "\n"
          log "Deleted #{existing_columns.length} deprecated columns"
        end
      end

      private

      def list_published_elements_without_position
        elements = ElementsWithoutPosition.published
        return if elements.none?

        log "\nKeeping #{elements.size} published elements without a position. " \
          "Run `bin/rake alchemy:tidy:element_positions` to fix them:", :message
        elements.each do |element|
          log "##{element.id} #{element.name} on page \"#{element.page.name}\" (##{element.page.id})", :message
        end
      end

      def destroy_orphaned_records(records, class_name)
        records.each do |record|
          log "Destroy orphaned #{class_name}: #{record.inspect}"
          record.destroy
        end
      end
    end
  end
end
