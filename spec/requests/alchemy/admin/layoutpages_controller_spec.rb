# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::LayoutpagesController do
  context "as an editor" do
    before { authorize_user(:as_editor) }

    context "with a layout page reserved for other roles" do
      let!(:open_page) { create(:alchemy_page, :layoutpage) }
      let!(:reserved_page) { create(:alchemy_page, :layoutpage, page_layout: "reserved") }

      before do
        allow(Alchemy::PageDefinition).to receive(:all).and_wrap_original do |original|
          original.call + [
            Alchemy::PageDefinition.new(name: "reserved", layoutpage: true, editable_by: ["admin"])
          ]
        end
      end

      def copy_button_for(page)
        ERB::Util.html_escape(
          insert_admin_clipboard_path(remarkable_type: :pages, remarkable_id: page.id)
        )
      end

      it "only shows copy buttons for editable pages", :aggregate_failures do
        get admin_layoutpages_path
        expect(response.body).to include(reserved_page.name)
        expect(response.body).to include(copy_button_for(open_page))
        expect(response.body).to_not include(copy_button_for(reserved_page))
      end
    end
  end

  context "as an author" do
    before { authorize_user(:as_author) }

    def update_page(page)
      patch admin_layoutpage_path(id: page.id, format: :turbo_stream),
        params: {page: {name: "Changed", tag_list: "changed"}},
        headers: {"Referer" => admin_layoutpages_url}
    end

    context "with a layout page" do
      let!(:page) { create(:alchemy_page, :layoutpage, name: "Footer", tag_list: "original") }

      it "can open the form" do
        get edit_admin_layoutpage_path(id: page.id)
        expect(response).to have_http_status(:ok)
        expect(response.body).to include('value="Footer"')
      end

      it "can change name and tags" do
        update_page(page)
        expect(response).to have_http_status(:ok)
        expect(page.reload).to have_attributes(name: "Changed", tag_names: ["changed"])
      end
    end

    context "with a layout page only editable by another role" do
      let!(:page) { create(:alchemy_page, :layoutpage, name: "Footer", tag_list: "original") }

      before do
        allow(Alchemy::PageDefinition).to receive(:get).with("footer") do
          Alchemy::PageDefinition.new(name: "footer", layoutpage: true, editable_by: ["editor"])
        end
      end

      it "cannot open the form" do
        get edit_admin_layoutpage_path(id: page.id)
        expect(response).to redirect_to(admin_dashboard_path)
      end

      it "cannot change name and tags", :aggregate_failures do
        update_page(page)
        expect(response).to redirect_to(admin_dashboard_path)
        expect(page.reload).to have_attributes(name: "Footer", tag_names: ["original"])
      end
    end

    context "with a content page" do
      let!(:page) { create(:alchemy_page, name: "About", tag_list: "original") }

      it "cannot open the form" do
        expect {
          get edit_admin_layoutpage_path(id: page.id)
        }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it "cannot change name and tags", :aggregate_failures do
        expect { update_page(page) }.to raise_error(ActiveRecord::RecordNotFound)
        expect(page.reload).to have_attributes(name: "About", tag_names: ["original"])
      end
    end
  end
end
