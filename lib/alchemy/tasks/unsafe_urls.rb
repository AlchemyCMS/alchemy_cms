# frozen_string_literal: true

module Alchemy
  module Tasks
    # Finds stored urls that carry a scheme not listed in
    # +Alchemy.config.allowed_url_schemes+.
    #
    # Records stored before the scheme validation was introduced are only
    # validated again on their next save, so they keep their url until an
    # editor touches them. The views refuse to render them into a href, this
    # reports them so they can be cleaned up.
    #
    # Used by the +alchemy:urls:report_unsafe+ rake task.
    module UnsafeUrls
      extend self

      INGREDIENT_URL_ATTRIBUTES = {
        "Alchemy::Ingredients::Link" => :value,
        "Alchemy::Ingredients::Picture" => :link,
        "Alchemy::Ingredients::Text" => :link
      }.freeze

      # @return [Array<Hash>]
      def report
        node_urls + ingredient_urls
      end

      private

      def node_urls
        Alchemy::Node.where.not(url: nil).find_each.filter_map do |node|
          row_for(node, :url)
        end
      end

      def ingredient_urls
        Alchemy::Ingredient.where(type: INGREDIENT_URL_ATTRIBUTES.keys).find_each.filter_map do |ingredient|
          row_for(ingredient, INGREDIENT_URL_ATTRIBUTES.fetch(ingredient.type))
        end
      end

      def row_for(record, attribute)
        url = record.public_send(attribute)
        return if Alchemy::SafeUrlValidator.safe_scheme?(url)

        {
          "type" => record.class.name,
          "id" => record.id,
          "attribute" => attribute.to_s,
          "url" => url
        }
      end
    end
  end
end
