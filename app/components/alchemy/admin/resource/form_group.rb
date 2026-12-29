# frozen_string_literal: true

module Alchemy
  module Admin
    module Resource
      # Renders a group of {Alchemy::Resource#form_groups}
      #
      # A group with a heading is rendered as fieldset.
      #
      # @example
      #   <%= render Alchemy::Admin::Resource::FormGroup.with_collection(resource_handler.form_groups, form: f) %>
      #
      # @param [Hash] :group
      #   a group with its +:heading+ and +:attributes+
      # @param [Alchemy::Forms::Builder] :form
      #   the form of the resource
      #
      class FormGroup < ViewComponent::Base
        with_collection_parameter :group

        delegate :resource_handler, to: :helpers

        attr_reader :form, :heading, :attributes

        erb_template <<~ERB
          <% if heading %>
            <fieldset class="resource-form-group">
              <legend><%= heading %></legend>
              <%= fields %>
            </fieldset>
          <% else %>
            <%= fields %>
          <% end %>
        ERB

        def initialize(group:, form:)
          @heading = group[:heading]
          @attributes = group[:attributes]
          @form = form
        end

        private

        def fields
          safe_join(resource_handler.form_rows(attributes).map { |row| form_row(row) })
        end

        def form_row(row)
          fields = render(FormField.with_collection(row, form:))
          row.many? ? tag.div(fields, class: "input-row resource-form-row") : fields
        end
      end
    end
  end
end
