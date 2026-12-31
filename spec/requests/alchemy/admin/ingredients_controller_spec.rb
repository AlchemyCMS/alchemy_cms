# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::IngredientsController do
  context "as an author on a published page" do
    let(:page) { create(:alchemy_page, :public) }

    before { authorize_user(:as_author) }

    def update_link(element)
      ingredient = Alchemy::Ingredients::Text.create!(element: element, role: "intro", value: "Intro")
      patch admin_ingredient_path(id: ingredient.id, format: :turbo_stream),
        params: {ingredient: {link: "https://example.com"}}
      ingredient.reload.link
    end

    it "cannot change an ingredient of the public version" do
      element = create(:alchemy_element, page_version: page.public_version)
      expect(update_link(element)).to be_nil
    end

    it "can change an ingredient of the draft version" do
      element = create(:alchemy_element, page_version: page.draft_version)
      expect(update_link(element)).to eq("https://example.com")
    end
  end
end
