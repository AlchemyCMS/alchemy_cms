# frozen_string_literal: true

module Alchemy
  module Admin
    module Resource
      # Renders an attribute of a resource card with an optional label
      #
      # @param [String, nil] :css_classes
      #   css classes that are added to the attribute
      # @param [Object, nil] :resource
      #   the resource of the card the attribute belongs to
      # @param [String, nil] :label
      #   the label shown in front of the value
      # @param [Lambda] :block
      #   a block that renders the value
      #
      class CardField < ViewComponent::Base
        attr_reader :block, :css_classes, :label

        erb_template <<~ERB
          <div class="resource-card-attribute <%= css_classes %>">
            <% if label.present? %>
              <span class="resource-card-label"><%= label %></span>
            <% end %>
            <span class="resource-card-value"><%= view_context.capture(@resource, &block) %></span>
          </div>
        ERB

        def initialize(css_classes, resource = nil, label: nil, &block)
          @css_classes = css_classes
          @resource = resource
          @label = label
          @block = block
        end
      end
    end
  end
end
