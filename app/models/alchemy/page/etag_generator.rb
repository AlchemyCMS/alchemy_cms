module Alchemy
  # Generates an ETag for a page.
  #
  # By default, it uses the page's id and the ids of its published elements.
  #
  # You can replace it with your own generator, i.e. to add user specific
  # state to the ETag:
  #
  #     Alchemy.config.page_cache.etag_generator = "MyApp::EtagGenerator"
  #
  # A custom generator is instantiated with the page and called with the
  # controller rendering it. It must return something +stale?(etag:)+ accepts.
  #
  # The controller is available as +context+ and gives access to the request,
  # i.e. +params+, +request+, +session+ and +current_ability+. The acting user
  # is +Alchemy::Current.user+.
  #
  #     class MyApp::EtagGenerator < Alchemy::Page::EtagGenerator
  #       def call(context = nil)
  #         super + [Alchemy::Current.user&.subscription_level, context.params[:variant]]
  #       end
  #     end
  #
  # NOTE: Do not reach for +context.helpers+. It memoizes a view context built
  # from the assigns as they are before the action ran, which leaves every
  # later +helpers+ call in that request looking at stale state.
  class Page::EtagGenerator
    attr_reader :page, :context

    # @param page [Alchemy::Page] The page for which to generate the ETag.
    def initialize(page)
      @page = page
    end

    # @return [Array<Object>]
    # @param context [ActionController::Base] The controller rendering the page.
    def call(context = nil)
      @context = context
      elements_cache_key = page.public_version&.elements&.published&.order(:id)&.pluck(:id)
      [page, elements_cache_key, Current.user]
    end
  end
end
