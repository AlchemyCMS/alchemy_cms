# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::VisitPageButton, type: :component do
  let(:alchemy_page) { create(:alchemy_page) }
  let(:component) { described_class.new(page: alchemy_page) }

  before do
    allow(component).to receive(:prefix_locale?) { false }
    allow(component).to receive(:render_icon) do
      Alchemy::Admin::Icon.new("external-link").call
    end
  end

  context "when page is not public" do
    it "renders disabled button" do
      render_inline component
      expect(page).to have_css("#visit_page_button a.disabled")
      expect(page).to have_css("sl-tooltip[content='#{Alchemy.t(:cannot_visit_unpublic_page)}']")
    end

    context "when published is set to true" do
      let(:component) { described_class.new(page: alchemy_page, published: true) }

      it "renders link to page" do
        render_inline component
        expect(page).to have_css("#visit_page_button a[target='_blank']:not(.disabled)")
      end
    end
  end

  context "when page is public" do
    let(:alchemy_page) { create(:alchemy_page, :public) }

    it "renders link to page" do
      render_inline component
      expect(page).to have_link(href: "http://test.host/#{alchemy_page.urlname}")
      expect(page).to have_css("sl-tooltip[content='Visit page']")
    end

    context "when site has a host" do
      before { alchemy_page.site.update_column(:host, "example.com") }

      it "uses the site host" do
        render_inline component
        expect(page).to have_link(href: "http://example.com/#{alchemy_page.urlname}")
      end
    end
  end
end
