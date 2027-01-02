# frozen_string_literal: true

module Alchemy
  # ActiveRecord scopes for Alchemy::Page
  #
  class Page < BaseRecord
    module PageScopes
      extend ActiveSupport::Concern

      included do
        # All pages of given page layout
        #
        scope :by_page_layout, ->(page_layout) { where(page_layout: page_layout) }

        # All language root pages
        #
        scope :language_roots, -> { where(language_root: true) }

        # All layout pages
        #
        scope :layoutpages, -> { where(layoutpage: true) }

        # All locked pages
        #
        scope :locked, -> { where.not(locked_at: nil).where.not(locked_by: nil) }

        # All pages locked by given user
        #
        scope :locked_by,
          ->(user) {
            if user.class.respond_to? :primary_key
              locked.where(locked_by: user.send(user.class.primary_key))
            end
          }

        # All not locked pages
        #
        scope :not_locked, -> { where(locked_at: nil, locked_by: nil) }

        # All not restricted pages
        #
        scope :not_restricted, -> { where(restricted: false) }

        # All restricted pages
        #
        scope :restricted, -> { where(restricted: true) }

        # All pages readable by the given user. Mirrors the +readable_by?+
        # predicate for a whole relation, so +accessible_by+ and the per
        # instance check stay in sync.
        #
        # Unrestricted pages are readable by everyone. Restricted pages are only
        # readable when one of their +permitted_roles+ matches a role of the
        # user. Roles are stored as a JSON array, so a single quoted role token
        # is matched with a portable LIKE. +sanitize_sql_like+ escapes any LIKE
        # wildcards in the role name so a role cannot smuggle in a +%+ or +_+;
        # the escape character is +!+ instead of the usual backslash to avoid
        # MySQL treating it as a string escape.
        #
        scope :readable_by,
          ->(user) {
            roles = Array(user&.alchemy_roles).map(&:to_s).select(&:present?)
            return not_restricted if roles.empty?

            column = "#{Alchemy::Page.table_name}.permitted_roles"
            conditions = roles.map { "#{column} LIKE ? ESCAPE '!'" }.join(" OR ")
            patterns = roles.map { |role| "%\"#{Alchemy::Page.sanitize_sql_like(role, "!")}\"%" }
            not_restricted.or(restricted.where(conditions, *patterns))
          }

        # All pages editable by the given user. Mirrors the +editable_by?+
        # predicate for a whole relation.
        #
        scope :editable_by,
          ->(user) {
            roles = Array(user&.alchemy_roles)
            reserved_layouts = PageDefinition.all.select do |definition|
              definition.editable_by.present? && (definition.editable_by & roles).none?
            end
            where.not(page_layout: reserved_layouts.map(&:name))
          }

        # All public pages
        #
        scope :published,
          -> {
            joins(:language, :versions)
              .merge(Language.published)
              .merge(PageVersion.published)
          }

        # All pages that are a published language root
        #
        scope :public_language_roots,
          -> {
            published.language_roots.where(
              language_code: Language.published.pluck(:language_code)
            )
          }

        # Pages that where updated by given user sorted by update time
        #
        scope :all_last_edited_from,
          ->(user) {
            where(updater_id: user.id).order("updated_at DESC")
          }

        # Returns all pages that have the given +language_id+
        #
        scope :with_language, ->(language_id) { where(language_id: language_id) }

        # Returns all content pages.
        #
        scope :contentpages, -> { where(layoutpage: [false, nil]) }

        # All searchable pages
        #
        scope :searchables, -> { not_restricted.published.contentpages }

        # All pages from +Alchemy::Current.site+
        #
        scope :from_current_site,
          -> {
            where(Language.table_name => {site_id: Current.site}).joins(:language)
          }

        # All pages for xml sitemap
        #
        scope :sitemap, -> { from_current_site.published.not_restricted.contentpages.where(sitemap: true) }
      end

      module ClassMethods
        # All pages that do not have any public version
        #
        def not_public(time = Time.current)
          where <<~SQL
            alchemy_pages.id NOT IN (
              SELECT alchemy_page_versions.page_id
              FROM alchemy_page_versions
              WHERE alchemy_page_versions.public_on <= '#{connection.quoted_date(time)}'
              AND (
                alchemy_page_versions.public_until IS NULL
                OR alchemy_page_versions.public_until >= '#{connection.quoted_date(time)}'
              )
            )
          SQL
        end

        def ransackable_scopes(_auth_object)
          [:published, :not_public, :restricted, :contentpages, :from_current_site, :searchables, :layoutpages, :by_page_layout]
        end
      end
    end
  end
end
