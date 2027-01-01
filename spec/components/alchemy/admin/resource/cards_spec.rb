# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::Resource::Cards, type: :component do
  let(:collection) { [] }
  let(:component) { described_class.new(collection) }

  subject(:render) do
    with_controller_class(Admin::EventsController) do
      render_inline(component)
    end
  end

  context "with data" do
    let(:custom_resource) { Struct.new(:name, :description) }

    let(:collection) {
      [
        custom_resource.new("Foo", "Awesome description"),
        custom_resource.new("Bar", "Another description")
      ]
    }

    def render_cards(&block)
      with_controller_class(Admin::EventsController) do
        render_inline(component, &block)
      end
    end

    it "renders a card for each resource" do
      render_cards { |cards| cards.title(:name) }
      expect(page).to have_selector(".resource-cards .resource-card", count: 2)
    end

    context "title" do
      it "renders the attribute value" do
        render_cards { |cards| cards.title(:name) }
        expect(page).to have_selector(".resource-card-title", text: "Foo")
      end

      it "renders the block" do
        render_cards { |cards| cards.title { |resource| "X#{resource.name}" } }
        expect(page).to have_selector(".resource-card-title", text: "XFoo")
      end
    end

    context "attribute" do
      it "renders the label and the value" do
        render_cards { |cards| cards.attribute(:description) }
        expect(page).to have_selector(".resource-card-attribute .resource-card-label", text: "Description")
        expect(page).to have_selector(".resource-card-attribute .resource-card-value", text: "Awesome description")
      end

      it "renders a custom label" do
        render_cards { |cards| cards.attribute(:description, label: "Info") }
        expect(page).to have_selector(".resource-card-label", text: "Info")
      end

      it "renders the block" do
        render_cards { |cards| cards.attribute(:description) { |resource| resource.description.upcase } }
        expect(page).to have_selector(".resource-card-value", text: "AWESOME DESCRIPTION")
      end
    end

    context "image" do
      it "renders an url" do
        render_cards { |cards| cards.image { "https://example.com/a.jpg" } }
        expect(page).to have_selector(".resource-card-image alchemy-picture-thumbnail[src='https://example.com/a.jpg']")
      end

      it "renders a picture thumbnail" do
        picture = build_stubbed(:alchemy_picture)
        allow(picture).to receive(:thumbnail_url) { "/thumb.jpg" }
        render_cards { |cards| cards.image { picture } }
        expect(page).to have_selector(".resource-card-image alchemy-picture-thumbnail[src='/thumb.jpg']")
      end

      it "renders a placeholder icon without image" do
        render_cards { |cards| cards.image { nil } }
        expect(page).to have_selector(".resource-card-image alchemy-icon[name='image']")
      end

      it "renders the given placeholder icon without image" do
        component = described_class.new(collection, icon: "book")
        with_controller_class(Admin::EventsController) do
          render_inline(component) { |cards| cards.image { nil } }
        end
        expect(page).to have_selector(".resource-card-image alchemy-icon[name='book']")
      end
    end

    context "actions" do
      it "renders the action with tooltip" do
        render_cards { |cards| cards.with_action(nil, "Edit") { "Foo" } }
        expect(page).to have_selector(".resource-card-tools sl-tooltip[content='Edit']", text: "Foo")
      end

      it "does not render the action without permission" do
        render_cards { |cards| cards.with_action(:unknown_permission) { "Foo" } }
        expect(page).to_not have_selector(".resource-card-tools", text: "Foo")
      end
    end

    context "sorting" do
      let(:query) { Event.ransack }
      let(:search_filter_params) { {} }
      let(:component) { described_class.new(collection, query:, search_filter_params:) }

      it "renders a sort select for sortable fields" do
        render_cards do |cards|
          cards.title(:name, sortable: true)
          cards.attribute(:description)
        end
        expect(page).to have_select("q[s]", options: ["Name ascending", "Name descending"])
        expect(page).to have_selector("select[name='q[s]'][form='resource_search'] option[value='name asc']")
        expect(page).to have_selector("select[name='q[s]'] option[value='name desc']")
      end

      context "with a sort param" do
        let(:search_filter_params) { {q: {s: "name desc"}} }

        it "selects the current sort order" do
          render_cards { |cards| cards.title(:name, sortable: true) }
          expect(page).to have_select("q[s]", selected: "Name descending")
        end
      end

      it "renders no sort select without sortable fields" do
        render_cards { |cards| cards.title(:name) }
        expect(page).to_not have_selector("select[name='q[s]']")
      end

      context "without a query" do
        let(:component) { described_class.new(collection) }

        it "renders no sort select" do
          render_cards { |cards| cards.title(:name, sortable: true) }
          expect(page).to_not have_selector("select[name='q[s]']")
        end
      end
    end
  end

  context "without a block" do
    let(:collection) { [create(:event, name: "My Event", description: "Lorem")] }

    before do
      allow_any_instance_of(Alchemy::Admin::Resource::Action).to receive(:can?) { true }
      render
    end

    it "renders the name as title" do
      expect(page).to have_selector(".resource-card-title", text: "My Event")
    end

    it "renders the other attributes" do
      expect(page).to have_selector(".resource-card-attribute .resource-card-value", text: "Lorem")
      expect(page).to_not have_selector(".resource-card-attribute .resource-card-label", text: /\AName\z/)
    end

    it "renders edit and delete buttons" do
      expect(page).to have_selector(".resource-card-tools sl-tooltip[content='Edit'] a[is='alchemy-dialog-link']")
      expect(page).to have_selector(".resource-card-tools sl-tooltip[content='Delete']")
    end
  end

  context "without any data" do
    before do
      render
    end

    it "renders an info message" do
      expect(page).to have_selector("alchemy-message", text: "Nothing found")
      expect(page).to_not have_selector(".resource-cards")
    end
  end
end
