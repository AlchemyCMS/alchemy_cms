# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::ElementsController do
  before do
    authorize_user(:as_admin)
  end

  describe "#collapse" do
    context "collapse element with ingredients" do
      let(:element) { create(:alchemy_element, :with_ingredients, folded: true) }

      context "with validations" do
        let(:element) { create(:alchemy_element, :with_ingredients, name: :all_you_can_eat) }

        it "saves without running validations" do
          post collapse_admin_element_path(id: element.id, format: :js)
          expect(element.reload).to be_folded
        end
      end
    end
  end

  describe "#publish" do
    let(:element) { create(:alchemy_element, public: false) }

    context "with turbo_stream request" do
      subject!(:publish) { patch publish_admin_element_path(id: element.id, format: :turbo_stream) }

      it "publishes element" do
        expect(element.reload).to be_public
      end

      it "replaces element editor via turbo stream" do
        expect(response.body).to include(%(<turbo-stream action="replace" target="element_#{element.id}">))
      end

      context "with validations" do
        let(:element) { create(:alchemy_element, :with_ingredients, name: :all_you_can_eat, public: false) }

        it "saves without running validations" do
          expect(element.reload).to be_public
        end
      end
    end

    context "scheduling with timezone" do
      let(:element) { create(:alchemy_element) }

      it "converts datetime-local values from user timezone to UTC" do
        patch publish_admin_element_path(id: element.id, format: :turbo_stream),
          params: {admin_timezone: "Hawaii", element: {public_on: "2026-06-15T10:00"}}

        expect(response).to have_http_status(:ok)
        # Hawaii is UTC-10, so 10:00 HST should be stored as 20:00 UTC
        expect(element.reload.public_on).to eq(Time.utc(2026, 6, 15, 20, 0))
      end
    end
  end

  describe "#update" do
    let(:element) { create(:alchemy_element) }

    context "if validation failed" do
      before do
        allow_any_instance_of(Alchemy::Element).to receive(:update).and_return(false)
      end

      it "returns 422 status" do
        patch admin_element_path(id: element.id, format: :turbo_stream)
        expect(response.status).to eq 422
      end

      it "responds with a warning growl turbo stream" do
        patch admin_element_path(id: element.id, format: :turbo_stream)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("<alchemy-growl type=\"warn\">")
      end
    end

    context "if validation succeeded" do
      it "replaces the publish page button reflecting the publishing state" do
        patch admin_element_path(id: element.id, format: :turbo_stream)
        expect(response.media_type).to eq("text/vnd.turbo-stream.html")
        expect(response.body).to include("publish_page_button")
        expect(response.body).to include(Alchemy.t(:explain_publishing))
      end

      context "with a nested element" do
        let(:parent) { create(:alchemy_element, name: "slider") }
        let(:element) { create(:alchemy_element, name: "slide", parent_element: parent) }

        it "replaces the preview text quote of the element and its parent" do
          patch admin_element_path(id: element.id, format: :turbo_stream)
          expect(response.body).to include("element_#{element.id}_preview_text_quote")
          expect(response.body).to include("element_#{parent.id}_preview_text_quote")
        end
      end
    end

    context "as an author" do
      let(:element) { create(:alchemy_element, :with_ingredients) }

      before { authorize_user(:as_author) }

      it "cannot create ingredients" do
        patch admin_element_path(id: element.id, format: :turbo_stream), params: {
          element: {
            ingredients_attributes: {
              "0" => {type: "Alchemy::Ingredients::Html", role: "injected", value: "<script>alert(1)</script>"}
            }
          }
        }

        expect(response).to have_http_status(:ok)
        expect(element.ingredients.pluck(:role)).not_to include("injected")
      end

      it "cannot change the type or related object of an ingredient" do
        ingredient = element.ingredient_by_role(:headline)

        patch admin_element_path(id: element.id, format: :turbo_stream), params: {
          element: {
            ingredients_attributes: {
              "0" => {
                id: ingredient.id,
                value: "<script>alert(1)</script>",
                type: "Alchemy::Ingredients::Html",
                related_object_type: "DummyUser",
                related_object_id: create(:alchemy_dummy_user).id
              }
            }
          }
        }

        expect(response).to have_http_status(:ok)
        expect(Alchemy::Ingredient.find(ingredient.id)).to have_attributes(
          class: Alchemy::Ingredients::Headline,
          value: "<script>alert(1)</script>",
          related_object_type: nil,
          related_object_id: nil
        )
      end
    end
  end

  context "as an author on a published page" do
    let(:page) { create(:alchemy_page, :public) }
    let(:public_version) { page.public_version }
    let!(:public_element) { create(:alchemy_element, :with_ingredients, page_version: public_version) }
    let!(:draft_element) { create(:alchemy_element, :with_ingredients, page_version: page.draft_version) }

    before { authorize_user(:as_author) }

    it "cannot add an element to the public version" do
      expect {
        post admin_page_elements_path(page_id: page.id, format: :turbo_stream),
          params: {element: {name: "article", page_version_id: public_version.id}}
      }.not_to change { public_version.elements.count }
    end

    it "can add an element to the draft version" do
      expect {
        post admin_page_elements_path(page_id: page.id, format: :turbo_stream),
          params: {element: {name: "article", page_version_id: page.draft_version.id}}
      }.to change { page.draft_version.elements.count }.by(1)
    end

    it "cannot change the ingredients of a published element" do
      ingredient = public_element.ingredient_by_role(:headline)
      patch admin_element_path(id: public_element.id, format: :turbo_stream), params: {
        element: {ingredients_attributes: {"0" => {id: ingredient.id, value: "Changed"}}}
      }
      expect(ingredient.reload.value).not_to eq("Changed")
    end

    it "cannot delete a published element" do
      delete admin_element_path(id: public_element.id, format: :json)
      expect(Alchemy::Element.exists?(public_element.id)).to be(true)
    end

    it "cannot hide a published element" do
      patch publish_admin_element_path(id: public_element.id, format: :turbo_stream)
      expect(public_element.reload).to be_public
    end

    it "cannot move a published element" do
      expect {
        post order_admin_elements_path(format: :json), params: {element_id: public_element.id, position: 5}
      }.not_to change { public_element.reload.position }
    end

    it "cannot nest a draft element below a published element" do
      post order_admin_elements_path(format: :json),
        params: {element_id: draft_element.id, parent_element_id: public_element.id, position: 1}
      expect(draft_element.reload.parent_element_id).to be_nil
    end
  end
end
