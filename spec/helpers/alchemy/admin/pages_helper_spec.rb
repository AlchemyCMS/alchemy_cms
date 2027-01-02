# frozen_string_literal: true

require "rails_helper"

describe Alchemy::Admin::PagesHelper do
  describe "#preview_sizes_for_select" do
    it "returns a options string of preview screen sizes for select tag" do
      expect(helper.preview_sizes_for_select).to match_array([
        ["Phone (360px)", 360],
        ["Small Tablet (640px)", 640],
        ["iPad Portrait (768px)", 768],
        ["iPad Landscape (1024px)", 1024],
        ["Laptop (1280px)", 1280],
        ["Desktop (1440px)", 1440]
      ])
    end
  end

  describe "#page_status_checkbox" do
    subject { helper.page_status_checkbox(page, :restricted) }

    context "when page has fixed attributes" do
      let(:page) { build(:alchemy_page, page_layout: "readonly") }

      it "returns disabled checkbox with tooltip" do
        expect(subject).to have_selector("label > sl-tooltip > input#page_restricted[disabled][type='checkbox']")
      end
    end

    context "when page has no fixed attributes" do
      let(:page) { build(:alchemy_page) }

      it "returns normal checkbox" do
        expect(subject).to have_selector("label > input#page_restricted[type='checkbox']")
        expect(subject).to_not have_selector("label > sl-tooltip > input[disabled][type='checkbox']")
      end
    end
  end
end
