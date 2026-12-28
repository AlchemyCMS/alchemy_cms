# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Alchemy::MessagesController", type: :request do
  # spec/models/alchemy/message_spec.rb reloads the class with other mailer fields.
  before(:all) do
    Alchemy.send(:remove_const, :Message) if Alchemy.const_defined?(:Message)
    load Alchemy::Engine.root.join("app/models/alchemy/message.rb")
  end

  let(:secret) { "Only for allowed visitors" }
  let(:page) { create(:alchemy_page, :public) }
  let(:element) do
    create(:alchemy_element, :with_ingredients, name: "article", page_version: page.public_version)
  end

  before do
    element.ingredient_by_role(:headline).update!(value: secret)
  end

  describe "POST /messages with an invalid message" do
    subject(:submit) do
      post alchemy.messages_path, params: {message: {contact_form_id: element.id, email: ""}}
    end

    context "for a public page" do
      it "renders the page again" do
        submit
        expect(response).to have_http_status(:ok)
        expect(response.body).to include(secret)
      end
    end

    context "for a public layout page" do
      let(:page) { create(:alchemy_page, :public, :layoutpage) }

      it "renders" do
        submit
        expect(response).to have_http_status(:ok)
      end
    end

    context "for a restricted page" do
      before { page.update!(restricted: true) }

      it "redirects guests to the login page" do
        submit
        expect(response).to redirect_to(Alchemy.config.login_path)
        expect(response.body).not_to include(secret)
      end

      context "as a member" do
        before { authorize_user(:as_member) }

        it "renders the page again" do
          submit
          expect(response).to have_http_status(:ok)
          expect(response.body).to include(secret)
        end

        context "without a permitted role" do
          before { page.update_columns(permitted_roles: ["vip"]) }

          it "does not render the page" do
            submit
            expect(response).to redirect_to(Alchemy.config.unauthorized_path)
            expect(response.body).not_to include(secret)
          end
        end
      end
    end

    context "for a scheduled page" do
      before { page.public_version.update_columns(public_on: 10.days.from_now) }

      it "does not render the page" do
        expect { submit }.to raise_error(ActionController::RoutingError)
      end
    end

    context "for an expired page" do
      before { page.public_version.update_columns(public_on: 10.days.ago, public_until: 1.day.ago) }

      it "does not render the page" do
        expect { submit }.to raise_error(ActionController::RoutingError)
      end
    end

    context "for an unpublished page" do
      let(:page) { create(:alchemy_page) }
      let(:element) do
        create(:alchemy_element, :with_ingredients, name: "article", page_version: page.draft_version)
      end

      it "does not render the page" do
        expect { submit }.to raise_error(ActionController::RoutingError)
      end
    end
  end
end
