# frozen_string_literal: true

module Alchemy
  module Admin
    # The button links to the page on the website if the page is public.
    #
    # == Example
    #
    #   <%= render Alchemy::Admin::VisitPageButton.new(page: @page) %>
    #
    class VisitPageButton < ViewComponent::Base
      delegate :alchemy, :prefix_locale?, :render_icon, to: :helpers

      attr_reader :page

      def initialize(page:, published: false)
        @page = page
        @published = published
      end

      def public?
        @published || page.public?
      end

      def page_url
        alchemy.show_page_url(
          urlname: page.urlname,
          locale: prefix_locale? ? page.language_code : nil,
          host: (page.site.host == "*") ? request.host : page.site.host
        )
      end
    end
  end
end
