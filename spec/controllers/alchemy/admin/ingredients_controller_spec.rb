# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::IngredientsController do
  routes { Alchemy::Engine.routes }

  let(:attachment) { build_stubbed(:alchemy_attachment) }
  let(:element) { create(:alchemy_element, name: "all_you_can_eat") }

  let(:ingredient) do
    stub_model(
      Alchemy::Ingredients::File,
      type: "Alchemy::Ingredients::File",
      element: element,
      attachment: attachment,
      role: "file"
    )
  end

  before do
    allow(Alchemy::Ingredient).to receive(:find).with(ingredient.id.to_s) { ingredient }
  end

  context "without authorized user" do
    describe "get :edit" do
      it "redirects to login path" do
        get :edit, params: {id: ingredient.id}
        expect(response).to redirect_to(Alchemy.config.login_path)
      end
    end

    describe "patch :update" do
      it "redirects to login path" do
        patch :update, params: {id: ingredient.id}
        expect(response).to redirect_to(Alchemy.config.login_path)
      end
    end
  end

  context "with autorized user" do
    before do
      authorize_user(:as_admin)
    end

    describe "get :edit" do
      subject { get(:edit, params: {id: ingredient.id}) }

      it "assigns @ingredient with the Ingredient found by id" do
        subject
        expect(assigns(:ingredient)).to eq(ingredient)
      end

      it "renders edit template" do
        expect(subject).to render_template("alchemy/admin/ingredients/edit")
      end
    end

    describe "patch :update" do
      let(:ingredient) do
        stub_model(
          Alchemy::Ingredients::Headline,
          type: "Alchemy::Ingredients::Text",
          element: element,
          role: "text"
        )
      end

      context "with permitted attributes" do
        let(:params) do
          {
            id: ingredient.id,
            ingredient: {
              level: "2",
              size: "3",
              dom_id: "se-id"
            }
          }
        end

        it "updates the attributes of ingredient" do
          patch :update, params: params, xhr: true
          expect(ingredient.level).to eq "2"
          expect(ingredient.size).to eq "3"
          expect(ingredient.dom_id).to eq "se-id"
        end

        context "with a picture ingredient having empty css class" do
          let(:ingredient) do
            stub_model(
              Alchemy::Ingredients::Picture,
              type: "Alchemy::Ingredients::Picture",
              element: element,
              role: "picture",
              data: {
                css_class: ""
              }
            )
          end

          render_views

          it "does not raise I18n ArgumentError" do
            expect {
              patch :update, params: params, format: :turbo_stream
            }.to_not raise_error
          end
        end
      end

      context "with unpermitted attributes" do
        let(:params) do
          {
            id: ingredient.id,
            ingredient: {
              foo: "Baz"
            }
          }
        end

        it "does not update the attributes of ingredient" do
          expect(ingredient).to receive(:update).with(ActionController::Parameters.new.permit)
          patch :update, params: params, xhr: true
        end
      end

      context "without attributes" do
        let(:params) do
          {
            id: ingredient.id
          }
        end

        it "does not update the attributes of ingredient" do
          expect(ingredient).to receive(:update).with(ActionController::Parameters.new)
          patch :update, params: params, xhr: true
        end
      end
    end

    it_behaves_like "having crop action", model_class: Alchemy::Ingredient do
      let(:picture) { build_stubbed(:alchemy_picture) }

      let(:croppable_resource) do
        Alchemy::Ingredients::Picture.new(
          element: element,
          picture: picture,
          role: "picture"
        )
      end
    end
  end

  context "as author on a page the author may not edit" do
    let(:ingredient) { create(:alchemy_ingredient_text, value: "Locked") }

    before do
      authorize_user(:as_author)
      allow_any_instance_of(Alchemy::Page).to receive(:editable_by?).and_return(false)
      allow(Alchemy::Ingredient).to receive(:find).and_call_original
    end

    describe "get :edit" do
      it "is not authorized" do
        get :edit, params: {id: ingredient.id}
        expect(response).to redirect_to(admin_dashboard_path)
      end
    end

    describe "patch :update" do
      it "does not update the ingredient" do
        expect {
          patch :update, params: {id: ingredient.id, ingredient: {dom_id: "hacked"}}, xhr: true
        }.not_to change { ingredient.reload.dom_id }
      end
    end
  end
end
