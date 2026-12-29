# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::Resource::FormField, type: :component do
  let(:event) { Event.new }

  let(:attribute) do
    Alchemy::Resource.new("admin/events").attributes.detect { _1[:name] == attribute_name }
  end

  before do
    with_controller_class(Admin::EventsController) do
      form = Alchemy::Forms::Builder.new(:event, event, vc_test_controller.view_context, {})
      render_inline(described_class.new(attribute:, form:))
    end
  end

  context "for a string" do
    let(:attribute_name) { "name" }

    it "renders a text field" do
      expect(page).to have_css("input#event_name[type='text']")
    end
  end

  context "for a text" do
    let(:attribute_name) { "description" }

    it "renders a text area" do
      expect(page).to have_css("textarea#event_description")
    end
  end

  context "for a datetime" do
    let(:attribute_name) { "starts_at" }

    it "renders a datepicker" do
      expect(page).to have_css("alchemy-datepicker[input-type='datetime'] input#event_starts_at")
    end
  end

  context "for a time" do
    let(:attribute_name) { "lunch_starts_at" }

    it "renders a time picker" do
      expect(page).to have_css("alchemy-datepicker[input-type='time'] input#event_lunch_starts_at")
    end
  end

  context "for a boolean" do
    let(:attribute_name) { "published" }

    it "renders a checkbox" do
      expect(page).to have_css("input#event_published[type='checkbox']")
    end
  end

  context "for a relation" do
    let(:attribute_name) { "location_id" }

    it "renders a select of the related records" do
      expect(page).to have_css("select#event_location_id[is='alchemy-select']")
    end
  end

  context "for an enum" do
    let(:attribute_name) { "event_type" }

    it "renders a select of the enum values" do
      expect(page).to have_css("select#event_event_type[is='alchemy-select']")
    end
  end

  context "for tags" do
    let(:event) { Event.new(tag_list: "wedding, party") }
    let(:attribute) { {name: "tag_list", type: :tags} }

    it "renders a tags autocomplete" do
      expect(page).to have_css("alchemy-tags-autocomplete input#event_tag_list[value='wedding,party']")
    end
  end
end
