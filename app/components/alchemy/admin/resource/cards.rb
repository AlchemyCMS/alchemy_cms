# frozen_string_literal: true

module Alchemy
  module Admin
    module Resource
      # Renders resources as a grid of cards with an image, a title, attributes and buttons
      #
      # == Example
      #
      #   <%= render Alchemy::Admin::Resource::Cards.new(@products, query: @query, search_filter_params: search_filter_params) do |cards| %>
      #     <% cards.image { |product| product.picture } %>
      #     <% cards.title :name, sortable: true %>
      #     <% cards.attribute :price, sortable: true %>
      #     <% cards.attribute :category do |product| %>
      #       <%= product.category&.name %>
      #     <% end %>
      #     <% cards.delete_button %>
      #     <% cards.edit_button %>
      #   <% end %>
      #
      # @param [ActiveRecord::Relation] :collection
      #   a collection of Alchemy::Resource objects that are shown as cards
      # @param [Ransack::Search] :query
      #   The ransack search object to allow sorting the cards
      # @param [String] :nothing_found_label (Alchemy.t("Nothing found"))
      #   The message that will be shown, if the collection is empty
      # @param [Hash] :search_filter_params ({})
      #   An additional hash that will attached to the delete and edit button to redirect back to
      #   the same page of the cards
      # @param [String] :icon (nil)
      #   the icon shown if a card has no image
      class Cards < ViewComponent::Base
        delegate :render_attribute,
          :resource_path,
          :render_icon,
          :edit_resource_path,
          :resource_handler,
          to: :helpers

        attr_reader :collection,
          :nothing_found_label,
          :search_filter_params,
          :sortable_fields

        renders_many :actions, ->(name, tooltip = nil, &block) do
          Action.new(name, tooltip, &block)
        end

        erb_template <<~ERB
          <% if collection.any? %>
            <% if sort_options.any? %>
              <div class="resource-cards-toolbar">
                <alchemy-auto-submit>
                  <%= label_tag "resource_cards_sort", Alchemy.t(:sorting, scope: [:resources, :cards]) %>
                  <%= select_tag "q[s]", options_for_select(sort_options, current_sort), id: "resource_cards_sort", form: "resource_search" %>
                </alchemy-auto-submit>
              </div>
            <% end %>
            <div class="resource-cards">
              <% collection.each do |resource| %>
                <article class="resource-card">
                  <% if @image_block %>
                    <div class="resource-card-image">
                      <%= render_image(resource) %>
                    </div>
                  <% end %>
                  <div class="resource-card-body">
                    <% if @title_block %>
                      <h3 class="resource-card-title">
                        <%= view_context.capture(resource, &@title_block) %>
                      </h3>
                    <% end %>
                    <% @attributes.each do |attribute| %>
                      <%= render field_for(attribute, resource) %>
                    <% end %>
                  </div>
                  <% if actions? %>
                    <div class="resource-card-tools">
                      <% actions.each do |action| %>
                        <%= render action_for(action, resource) %>
                      <% end %>
                    </div>
                  <% end %>
                </article>
              <% end %>
            </div>
          <% else %>
            <alchemy-message type="info">
              <%= nothing_found_label %>
            </alchemy-message>
          <% end %>
        ERB

        def initialize(collection, query: nil, nothing_found_label: Alchemy.t("Nothing found"), search_filter_params: {}, icon: nil)
          @collection = collection
          @query = query
          @nothing_found_label = nothing_found_label
          @search_filter_params = search_filter_params
          @icon = icon
          @attributes = []
          @sortable_fields = []
        end

        # The block returns an Alchemy::Picture, an image url or nil to show the placeholder icon
        def image(&block)
          @image_block = block
        end

        def title(name = nil, sortable: false, &block)
          @title_block = block || attribute_block(name)
          add_sortable_field(name) if sortable
        end

        def attribute(name, label: nil, sortable: false, type: nil, &block)
          label ||= resource_handler.model.human_attribute_name(name)
          type ||= resource_handler.model.columns_hash[name.to_s]&.type
          @attributes << {
            css_classes: [name, type].compact.join(" "),
            label: label,
            block: block || attribute_block(name, type)
          }
          add_sortable_field(name, label) if sortable
        end

        def delete_button(tooltip: Alchemy.t("Delete"), confirm_message: Alchemy.t("Are you sure?"))
          with_action(:destroy, tooltip) do |resource|
            helpers.delete_button(resource_path(resource, search_filter_params), {message: confirm_message})
          end
        end

        def edit_button(tooltip: Alchemy.t("Edit"), dialog_title: tooltip, dialog_size: nil)
          with_action(:edit, tooltip) do |resource|
            helpers.link_to_dialog render_icon(:edit),
              edit_resource_path(resource, search_filter_params),
              {
                size: dialog_size,
                title: dialog_title
              }.compact,
              class: "icon_button"
          end
        end

        private

        def attribute_block(name, type = nil)
          type ||= resource_handler.model.columns_hash[name.to_s]&.type
          attribute = resource_handler.attributes.find { |item| item[:name] == name.to_s } || {name: name, type: type}
          lambda do |resource|
            text = render_attribute(resource, attribute, truncate: false).to_s
            content_tag(:span, text, title: strip_tags(text).presence)
          end
        end

        def add_sortable_field(name, label = resource_handler.model.human_attribute_name(name))
          @sortable_fields << [name.to_s, label]
        end

        def sort_options
          return [] unless @query

          sortable_fields.flat_map do |name, label|
            [
              [Alchemy.t(:ascending, scope: [:resources, :cards], attribute: label), "#{name} asc"],
              [Alchemy.t(:descending, scope: [:resources, :cards], attribute: label), "#{name} desc"]
            ]
          end
        end

        def current_sort
          search_filter_params.dig(:q, :s) || @query.sorts.first&.then { |sort| "#{sort.name} #{sort.dir}" }
        end

        def render_image(resource)
          image = @image_block.call(resource)
          case image
          when Alchemy::Picture
            render PictureThumbnail.new(image, size: :large)
          when String
            image.present? ? content_tag("alchemy-picture-thumbnail", nil, src: image) : placeholder
          else
            placeholder
          end
        end

        def placeholder
          render_icon(@icon || "image", size: "xl")
        end

        def field_for(attribute, resource)
          CardField.new(attribute[:css_classes], resource, label: attribute[:label], &attribute[:block])
        end

        # A fresh action instance is built for every resource because ViewComponent
        # instances are single-use and may not be rendered more than once.
        def action_for(action, resource)
          Action.new(action.name, action.tooltip, resource, &action.block)
        end

        def before_render
          # The block passed to render declares the fields, but ViewComponent only evaluates it lazily.
          content
          if @image_block.nil? && @title_block.nil? && @attributes.empty? && !actions?
            name, *others = resource_handler.sorted_attributes
            title(name[:name], sortable: true) if name
            others.each { |attribute| attribute(attribute[:name], sortable: true) }
            delete_button
            edit_button
          end
        end
      end
    end
  end
end
