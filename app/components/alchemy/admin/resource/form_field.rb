# frozen_string_literal: true

module Alchemy
  module Admin
    module Resource
      # Renders the form field of a resource attribute
      #
      # @example
      #   <%= render Alchemy::Admin::Resource::FormField.with_collection(attributes, form: f) %>
      #
      # @param [Hash] :attribute
      #   an attribute of {Alchemy::Resource#form_groups}
      # @param [Alchemy::Forms::Builder] :form
      #   the form of the resource
      #
      class FormField < ViewComponent::Base
        with_collection_parameter :attribute

        delegate :resource_attribute_field_options, to: :helpers

        attr_reader :form, :attribute

        erb_template <<~ERB
          <% if relation = attribute[:relation] %>
            <%= form.association relation[:name].to_sym,
              collection: relation[:collection],
              label_method: relation[:attr_method],
              include_blank: Alchemy.t(:blank, scope: 'resources.relation_select'),
              input_html: {is: 'alchemy-select'} %>
          <% elsif attribute[:type].in? %i[date time datetime] %>
            <%= form.datepicker attribute[:name], resource_attribute_field_options(attribute) %>
          <% elsif attribute[:enum].present? %>
            <%= form.input attribute[:name],
              collection: attribute[:enum],
              include_blank: Alchemy.t(:blank, scope: 'resources.relation_select'),
              input_html: {is: 'alchemy-select'} %>
          <% elsif attribute[:type] == :tags %>
            <div class="input tags">
              <%= form.label :tag_list, class: "control-label" %>
              <%= render Alchemy::Admin::TagsAutocomplete.new do %>
                <%= form.text_field :tag_list, value: form.object.tag_list.join(",") %>
              <% end %>
            </div>
          <% else %>
            <%= form.input attribute[:name], resource_attribute_field_options(attribute) %>
          <% end %>
        ERB

        def initialize(attribute:, form:)
          @attribute = attribute
          @form = form
        end
      end
    end
  end
end
