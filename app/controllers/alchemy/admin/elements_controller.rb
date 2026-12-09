# frozen_string_literal: true

module Alchemy
  module Admin
    class ElementsController < Alchemy::Admin::BaseController
      helper Alchemy::Admin::IngredientsHelper

      before_action :load_page_and_version, only: [:index, :new]
      include Alchemy::Admin::Clipboard
      include Alchemy::Admin::PreviewTime

      before_action :load_element, only: [:update, :destroy, :collapse, :expand, :publish]
      authorize_resource class: Alchemy::Element, except: [:index]
      before_action(only: [:update, :destroy, :collapse, :expand, :publish]) do
        authorize! :edit_content, @element.page
      end

      def index
        authorize! :edit_content, @page

        preloaded = Alchemy::ElementPreloader
          .new(page_version: @page_version)
          .call

        @elements = preloaded.reject(&:fixed?)
        @fixed_elements = preloaded.select(&:fixed?)
      end

      def new
        authorize! :edit_content, @page
        @parent_element = Element.find_by(id: params[:parent_element_id])
        @elements = @page.available_elements_within_current_scope(@parent_element)
        @element = @page_version.elements.build
        clipboard_items
      end

      # Creates a element as discribed in config/alchemy/elements.yml on page via AJAX.
      def create
        @page_version = PageVersion.find(params[:element][:page_version_id])
        @page = @page_version.page
        authorize! :edit_content, @page
        Element.transaction do
          @paste_from_clipboard = params[:paste_from_clipboard].present?
          @element = if @paste_from_clipboard
            paste_element_from_clipboard
          else
            Element.new(create_element_params)
          end
          if @page.definition.insert_elements_at == "top"
            @insert_at_top = true
            @element.position = 1
          end
        end
        if @element.save
          render :create, status: 201
        else
          @parent_element = @element.parent_element
          @element.page_version = @page_version
          @elements = @page.available_elements_within_current_scope(@parent_element)
          render :new, status: 422
        end
      end

      # Updates the element and all ingredients in the element.
      #
      def update
        if @element.update(element_params)
          render json: {
            notice: Alchemy.t(:element_saved),
            previewText: Rails::Html::SafeListSanitizer.new.sanitize(@element.preview_text),
            ingredientAnchors: @element.ingredients.filter_map do |ingredient|
              if ingredient.settings[:anchor]
                {
                  ingredientId: ingredient.id,
                  active: ingredient.dom_id.present?
                }
              end
            end
          }.merge(pagePublicationData(@element.page))
        else
          @warning = Alchemy.t("Validation failed")
          render json: {
            warning: @warning,
            errorMessage: Alchemy.t(:ingredient_validations_headline),
            ingredientsWithErrors: @element.ingredients_with_errors.map do |ingredient|
              {
                id: ingredient.id,
                errorMessage: ingredient.errors.messages[:value].to_sentence
              }
            end
          }, status: 422
        end
      end

      def destroy
        @element.destroy

        render json: {
          message: Alchemy.t("Successfully deleted element") % {element: @element.display_name}
        }.merge(pagePublicationData(@element.page))
      end

      def publish
        if schedule_element_params.present?
          @element.assign_attributes(schedule_element_params)
          @element.skip_ingredient_validations = true
          @element.save
          status = @element.valid? ? 200 : 422
        else
          @element.public = !@element.public?
          @element.save(validate: false)
          status = 200
        end

        respond_to do |format|
          format.turbo_stream do
            @page = @element.page
            render status:
          end
        end
      end

      def order
        @element = Element.find(params[:element_id])
        authorize! :edit_content, @element.page
        if params[:parent_element_id].present?
          authorize! :edit_content, Element.find(params[:parent_element_id]).page
        end

        # Update position
        @element.parent_element_id = params[:parent_element_id]
        @element.position = params[:position]

        # Skip validations when updating position, since new records may not yet meet all
        # validation requirements.
        @element.save(validate: false)

        render json: {
          message: Alchemy.t(:successfully_saved_element_position),
          preview_text: @element.preview_text
        }.merge(pagePublicationData(@element.page))
      end

      # Collapses the element, all nested elements and persists the state in the db
      #
      def collapse
        # We do not want to trigger the touch callback or any validations
        @element.update_columns(folded: true)
        # Collapse all nested elements (except compact ones which stay as-is)
        nested_element_ids = nested_element_ids_to_collapse(@element)
        Alchemy::Element.where(id: nested_element_ids).update_all(folded: true)

        render json: {
          nestedElementIds: nested_element_ids,
          title: Alchemy.t(@element.folded? ? :show_element_content : :hide_element_content)
        }
      end

      # Expands the element, all parents and persists the state in the db
      #
      def expand
        # We do not want to trigger the touch callback or any validations
        @element.update_columns(folded: false)
        # We want to expand the upper most parent first in order to prevent
        # re-painting issues in the browser
        parent_element_ids = @element.folded_parent_element_ids.reverse
        Alchemy::Element.where(id: parent_element_ids).update_all(folded: false)

        render json: {
          parentElementIds: parent_element_ids,
          title: Alchemy.t(@element.folded? ? :show_element_content : :hide_element_content)
        }
      end

      private

      def load_page_and_version
        @page_version = PageVersion.find(params[:page_version_id])
        @page = @page_version.page
      end

      # Collects IDs of nested elements that should be collapsed.
      # Skips compact elements (they retain their fold state).
      # Optimized to use a single query instead of N queries for N levels.
      def nested_element_ids_to_collapse(element)
        all_elements = Element
          .where(page_version_id: element.page_version_id)
          .select(:id, :parent_element_id, :folded, :name)
          .to_a

        children_by_parent = all_elements.group_by(&:parent_element_id)

        ids = []
        stack = [element.id]

        while stack.any?
          current_id = stack.pop
          children = children_by_parent[current_id] || []

          children.reject(&:compact?).each do |child|
            ids << child.id if child.expanded?
            stack << child.id
          end
        end

        ids
      end

      def load_element
        @element = Element.find(params[:id])
      end

      def clipboard_items
        @clipboard_items = Element.all_from_clipboard_for_page(clipboard, @page)
      end

      def pagePublicationData(page)
        {
          pageHasUnpublishedChanges: page.has_unpublished_changes?,
          publishButtonTooltip: Alchemy.t(:explain_publishing)
        }
      end

      def paste_element_from_clipboard
        @source_element = Element.find(item_from_clipboard["id"])
        authorize! :edit_content, @source_element.page
        element = Element.copy(
          @source_element,
          {
            parent_element_id: create_element_params[:parent_element_id],
            page_version_id: @page_version.id
          }
        )
        if item_from_clipboard["action"] == "cut"
          @cut_element_id = @source_element.id
          remove_resource_from_clipboard(@source_element)
        end
        element
      end

      def element_params
        params.fetch(:element, {}).permit(:tag_list, ingredients_attributes: {})
      end

      def create_element_params
        params.require(:element).permit(:name, :page_version_id, :parent_element_id)
      end

      def schedule_element_params
        params[:element]&.permit(:public_on, :public_until)
      end
    end
  end
end
