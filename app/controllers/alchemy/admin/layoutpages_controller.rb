# frozen_string_literal: true

module Alchemy
  module Admin
    class LayoutpagesController < Alchemy::Admin::BaseController
      authorize_resource class: :alchemy_admin_layoutpages

      include Alchemy::Admin::CurrentLanguage
      include Alchemy::Admin::Clipboard

      helper Alchemy::Admin::PagesHelper

      def index
        @layout_pages = Page.layoutpages.where(language: @current_language)
        @languages = Language.on_current_site
      end

      def edit
        @page = Page.layoutpages.find(params[:id])
        authorize! :edit_content, @page
      end

      def update
        @page = Page.layoutpages.find(params[:id])
        authorize! :edit_content, @page
        if @page.update(page_params)
          @notice = Alchemy.t("Page saved", name: @page.name)
          @while_page_edit = request.referer.include?("edit")
          render "alchemy/admin/pages/update"
        else
          render :edit, status: 422
        end
      end

      private

      def page_params
        params.require(:page).permit(
          :name,
          :tag_list
        )
      end
    end
  end
end
