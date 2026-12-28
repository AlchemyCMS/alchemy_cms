# frozen_string_literal: true

module Alchemy
  module Configurations
    class PageCache < Alchemy::Configuration
      # === Page caching max age
      #
      # Control the max-age duration in seconds in the cache-control header.
      #
      option :max_age, :integer, default: 600

      # === Page caching stale-while-revalidate
      #
      # Set stale-while-revalidate cache-control header.
      #
      option :stale_while_revalidate, :integer

      # === Page ETag generator
      #
      # The class generating the ETag Alchemy sends for a cached page.
      #
      # The default generator builds the ETag from the page, its published
      # element ids and the current user. Apps or gems that render
      # user-specific content need to add that state themselves, otherwise
      # caches keep revalidating into a stale response.
      #
      # It is instantiated with the page and called with the controller
      # rendering it — see +Alchemy::Page::EtagGenerator+ for the interface.
      #
      # == Example
      #     Alchemy.config.page_cache.etag_generator = "MyApp::EtagGenerator"
      option :etag_generator, :class, default: "Alchemy::Page::EtagGenerator"
    end
  end
end
