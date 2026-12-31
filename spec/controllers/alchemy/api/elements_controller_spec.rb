# frozen_string_literal: true

require "rails_helper"

module Alchemy
  describe Api::ElementsController do
    routes { Alchemy::Engine.routes }

    describe "#index" do
      let(:page_version) { create(:alchemy_page_version, :published) }

      before do
        2.times { create(:alchemy_element, page_version: page_version) }
        # Create a slider element which auto-generates a nested slide element
        create(:alchemy_element, :with_nestable_elements, page_version: page_version)
      end

      it "returns all not nested elements from published versions as json objects" do
        get :index, params: {format: :json}

        expect(response.status).to eq(200)
        expect(response.media_type).to eq("application/json")

        result = JSON.parse(response.body)
        expect(result).to have_key("elements")
        expect(result["elements"].last["nested_elements"]).to_not be_empty
        expect(result["elements"].size).to eq(3)
      end

      context "with page_id param" do
        let!(:other_page) { create(:alchemy_page, :public) }
        let!(:other_element) { create(:alchemy_element, page_version: other_page.public_version) }

        it "returns only elements from this pages public version" do
          get :index, params: {page_id: other_page.id, format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("elements")
          expect(result["elements"].size).to eq(1)
          expect(result["elements"][0]["page_id"]).to eq(other_page.id)
        end
      end

      context "with empty page_id param" do
        it "returns all not nested elements" do
          get :index, params: {page_id: "", format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("elements")
          expect(result["elements"].size).to eq(3)
        end
      end

      context "with named param" do
        let!(:other_page) { create(:alchemy_page, :public) }
        let!(:other_element) { create(:alchemy_element, name: "news", page_version: other_page.public_version) }

        it "returns only elements named like this." do
          get :index, params: {named: "news", format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("elements")
          expect(result["elements"].size).to eq(1)
          expect(result["elements"][0]["name"]).to eq("news")
        end
      end

      context "with empty named param" do
        it "returns all not nested elements" do
          get :index, params: {named: "", format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("elements")
          expect(result["elements"].size).to eq(3)
        end
      end

      context "as author" do
        before do
          authorize_user(build(:alchemy_dummy_user, :as_author))
        end

        it "returns all not nested elements" do
          get :index, params: {format: :json}

          expect(response.status).to eq(200)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("elements")
          expect(result["elements"].size).to eq(3)
        end
      end

      context "with multiple sites and languages" do
        let!(:site_1) { create(:alchemy_site, :public, host: "site-one.example.com") }
        let!(:site_1_language) { create(:alchemy_language, site: site_1) }
        let!(:current_page) { create(:alchemy_page, :public, language: site_1_language) }
        let!(:current_element) { create(:alchemy_element, page_version: current_page.public_version) }
        let!(:restricted_page) { create(:alchemy_page, :public, :restricted, language: site_1_language) }
        let!(:restricted_element) { create(:alchemy_element, page_version: restricted_page.public_version) }
        let!(:non_public_language) { create(:alchemy_language, :german, public: false, site: site_1) }
        let!(:non_public_language_page) { create(:alchemy_page, :public, language: non_public_language) }
        let!(:non_public_language_element) do
          create(:alchemy_element, page_version: non_public_language_page.public_version)
        end
        let!(:hidden_site) { create(:alchemy_site, name: "Hidden Site", host: "hidden.example.com", public: false) }
        let!(:hidden_site_language) { create(:alchemy_language, :german, site: hidden_site) }
        let!(:hidden_site_page) { create(:alchemy_page, :public, language: hidden_site_language) }
        let!(:hidden_site_element) { create(:alchemy_element, page_version: hidden_site_page.public_version) }

        before { request.host = site_1.host }

        context "as guest user" do
          it "only returns published unrestricted elements from the current site in published languages" do
            get :index, params: {format: :json}

            result = JSON.parse(response.body)
            expect(result["elements"].map { |e| e["id"] }).to match_array([current_element.id])
          end

          it "does not return hidden site elements when filtered by page_id" do
            get :index, params: {page_id: hidden_site_page.id, format: :json}

            result = JSON.parse(response.body)
            expect(result["elements"]).to be_empty
          end
        end

        context "as member user" do
          before do
            authorize_user(build(:alchemy_dummy_user, :as_member))
          end

          it "returns published current site elements readable by members, but no foreign or hidden-language elements" do
            get :index, params: {format: :json}

            result = JSON.parse(response.body)
            expect(result["elements"].map { |e| e["id"] }).to match_array([
              current_element.id,
              restricted_element.id
            ])
          end

          it "does not return hidden site elements when filtered by page_id" do
            get :index, params: {page_id: hidden_site_page.id, format: :json}

            result = JSON.parse(response.body)
            expect(result["elements"]).to be_empty
          end
        end
      end
    end

    describe "#show" do
      let(:page) { create(:alchemy_page) }
      let(:page_version) { create(:alchemy_page_version, :published, page: page) }
      let(:element) { create(:alchemy_element, page_version: page_version, position: 1) }

      it "returns element as json" do
        get :show, params: {id: element.id, format: :json}

        expect(response.status).to eq(200)
        expect(response.media_type).to eq("application/json")

        result = JSON.parse(response.body)

        expect(result["id"]).to eq(element.id)
      end

      context "requesting an restricted element" do
        let(:page) { create(:alchemy_page, restricted: true) }

        it "responds with 403" do
          get :show, params: {id: element.id, format: :json}

          expect(response.status).to eq(403)
          expect(response.media_type).to eq("application/json")

          result = JSON.parse(response.body)

          expect(result).to have_key("error")
          expect(result["error"]).to eq("Not authorized")
        end
      end

      context "requesting an element of an unpublished page version" do
        let(:page_version) { create(:alchemy_page_version, page: page) }

        it "responds with 403" do
          get :show, params: {id: element.id, format: :json}

          expect(response.status).to eq(403)
        end
      end

      context "as author" do
        before { authorize_user(build(:alchemy_dummy_user, :as_author)) }

        context "requesting an element of a page the user may not edit" do
          before do
            allow_any_instance_of(Alchemy::Page).to receive(:editable_by?).and_return(false)
          end

          it "returns elements of a published page version" do
            get :show, params: {id: element.id, format: :json}

            expect(response.status).to eq(200)
          end

          it "responds with 403 for elements of the draft version" do
            draft_element = create(:alchemy_element, page_version: page.draft_version)

            get :show, params: {id: draft_element.id, format: :json}

            expect(response.status).to eq(403)
          end

          it "responds with 403 for elements of a scheduled page version" do
            page_version.update!(public_on: 1.day.from_now)

            get :show, params: {id: element.id, format: :json}

            expect(response.status).to eq(403)
          end
        end

        it "returns draft elements of a page the user may edit" do
          draft_element = create(:alchemy_element, page_version: page.draft_version)

          get :show, params: {id: draft_element.id, format: :json}

          expect(response.status).to eq(200)
        end
      end

      context "with multiple sites and languages" do
        let!(:site_1) { create(:alchemy_site, :public, host: "site-one.example.com") }
        let!(:site_1_language) { create(:alchemy_language, site: site_1) }
        let(:page) { create(:alchemy_page, :public, language: site_1_language) }
        let(:page_version) { page.public_version }
        let(:element) { create(:alchemy_element, page_version: page_version, position: 1) }
        let!(:non_public_language) { create(:alchemy_language, :german, public: false, site: site_1) }
        let!(:non_public_language_page) { create(:alchemy_page, :public, language: non_public_language) }
        let!(:non_public_language_element) do
          create(:alchemy_element, page_version: non_public_language_page.public_version)
        end
        let!(:hidden_site) { create(:alchemy_site, name: "Hidden Site", host: "hidden.example.com", public: false) }
        let!(:hidden_site_language) { create(:alchemy_language, :german, site: hidden_site) }
        let!(:hidden_site_page) { create(:alchemy_page, :public, language: hidden_site_language) }
        let!(:hidden_site_element) { create(:alchemy_element, page_version: hidden_site_page.public_version) }

        before { request.host = site_1.host }

        it "returns a current site element as json" do
          get :show, params: {id: element.id, format: :json}

          expect(response.status).to eq(200)
          expect(JSON.parse(response.body)["id"]).to eq(element.id)
        end

        it "responds with 403 for an element from another site" do
          get :show, params: {id: hidden_site_element.id, format: :json}

          expect(response.status).to eq(403)
          expect(JSON.parse(response.body)["error"]).to eq("Not authorized")
        end

        it "responds with 403 for an element from a non-public language" do
          get :show, params: {id: non_public_language_element.id, format: :json}

          expect(response.status).to eq(403)
          expect(JSON.parse(response.body)["error"]).to eq("Not authorized")
        end

        context "as member user" do
          before do
            authorize_user(build(:alchemy_dummy_user, :as_member))
          end

          it "responds with 403 for an element from another site" do
            get :show, params: {id: hidden_site_element.id, format: :json}

            expect(response.status).to eq(403)
          end

          it "responds with 403 for an element from a non-public language" do
            get :show, params: {id: non_public_language_element.id, format: :json}

            expect(response.status).to eq(403)
          end
        end
      end
    end
  end
end
