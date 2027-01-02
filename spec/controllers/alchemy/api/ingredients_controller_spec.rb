# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Api::IngredientsController do
  routes { Alchemy::Engine.routes }

  describe "#index" do
    let(:page) { create(:alchemy_page) }
    let(:element) { create(:alchemy_element, page_version: page.draft_version) }
    let!(:ingredient) { create(:alchemy_ingredient_text, element: element) }

    context "as guest user" do
      it "returns no ingredients" do
        get :index, params: {format: :json}

        expect(response.status).to eq(200)
        expect(response.media_type).to eq("application/json")

        result = JSON.parse(response.body)

        expect(result).to have_key("ingredients")
        expect(result["ingredients"].size).to be_zero
      end
    end

    context "as author" do
      before do
        authorize_user(build(:alchemy_dummy_user, :as_author))
      end

      it "returns all ingredients" do
        get :index, params: {format: :json}

        expect(response.status).to eq(200)
        expect(response.media_type).to eq("application/json")

        result = JSON.parse(response.body)

        expect(result).to have_key("ingredients")
        expect(result["ingredients"].size).to eq Alchemy::Ingredient.count
      end

      context "with page_id" do
        let(:public_page) { create(:alchemy_page, :public) }
        let(:other_draft_element) { create(:alchemy_element, page_version: public_page.draft_version) }
        let(:other_public_element) { create(:alchemy_element, page_version: public_page.public_version) }
        let!(:other_draft_ingredient) { create(:alchemy_ingredient_text, element: other_draft_element) }
        let!(:other_public_ingredient) { create(:alchemy_ingredient_text, element: other_public_element) }

        it "returns only draft ingredients from this page" do
          get :index, params: {page_id: public_page.id, format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("ingredients")
          expect(result["ingredients"].size).to eq(1)
          expect(result["ingredients"][0]["element_id"]).to eq(other_draft_element.id)
        end
      end

      context "with a page layout reserved for other roles" do
        let(:reserved_page) { create(:alchemy_page, :public, page_layout: "reserved") }
        let(:draft_element) { create(:alchemy_element, page_version: reserved_page.draft_version) }
        let(:public_element) { create(:alchemy_element, page_version: reserved_page.public_version) }

        let(:result) { JSON.parse(response.body) }

        before do
          allow(Alchemy::PageDefinition).to receive(:all).and_wrap_original do |original|
            original.call + [Alchemy::PageDefinition.new(name: "reserved", editable_by: ["admin"])]
          end
          create(:alchemy_ingredient_text, element: draft_element, value: "Draft text")
          create(:alchemy_ingredient_text, element: public_element, value: "Public text")
        end

        it "does not return ingredients of the reserved page" do
          get :index, params: {format: :json}

          expect(result["ingredients"].map { _1["id"] }).to eq([ingredient.id])
        end

        it "returns no ingredients with page_id" do
          get :index, params: {page_id: reserved_page.id, format: :json}

          expect(response.status).to eq(200)
          expect(result["ingredients"]).to be_empty
        end

        it "returns no ingredients of the reserved page with multiple page_ids" do
          get :index, params: {page_id: [page.id, reserved_page.id], format: :json}

          expect(result["ingredients"].map { _1["id"] }).to eq([ingredient.id])
        end

        context "as a user with one of the roles" do
          before { authorize_user(build(:alchemy_dummy_user, :as_admin)) }

          it "returns all ingredients" do
            get :index, params: {format: :json}

            expect(result["ingredients"].size).to eq(Alchemy::Ingredient.count)
          end

          it "returns the draft ingredients with page_id" do
            get :index, params: {page_id: reserved_page.id, format: :json}

            expect(result["ingredients"].map { _1["value"] }).to eq(["Draft text"])
          end
        end
      end
    end
  end
end
