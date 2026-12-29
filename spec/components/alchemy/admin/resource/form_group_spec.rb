# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Admin::Resource::FormGroup, type: :component do
  let(:attributes) do
    all = Alchemy::Resource.new("admin/events").attributes
    attribute_names.map { |name| all.detect { _1[:name] == name } }
  end

  let(:attribute_names) { %w[name description] }

  before do
    with_controller_class(Admin::EventsController) do
      form = Alchemy::Forms::Builder.new(:event, Event.new, vc_test_controller.view_context, {})
      render_inline(described_class.new(group: {heading:, attributes:}, form:))
    end
  end

  context "with a heading" do
    let(:heading) { "Details" }

    it "renders the fields in a fieldset with the heading as legend" do
      expect(page).to have_css("fieldset.resource-form-group legend", text: "Details")
      expect(page).to have_css("fieldset.resource-form-group #event_name")
      expect(page).to have_css("fieldset.resource-form-group #event_description")
    end
  end

  context "without a heading" do
    let(:heading) { nil }

    it "renders the fields without a fieldset" do
      expect(page).to_not have_css("fieldset")
      expect(page).to have_css("#event_name")
      expect(page).to have_css("#event_description")
    end
  end

  context "with the start and end of a date range" do
    let(:heading) { nil }
    let(:attribute_names) { %w[name starts_at ends_at] }

    it "renders them in one row" do
      expect(page).to have_css(".input-row.resource-form-row > alchemy-datepicker #event_starts_at")
      expect(page).to have_css(".input-row.resource-form-row > alchemy-datepicker #event_ends_at")
      expect(page).to_not have_css(".input-row #event_name")
    end
  end
end

RSpec.describe Alchemy::Admin::Resource::FormGroup, "as collection", type: :component do
  let(:groups) do
    all = Alchemy::Resource.new("admin/events").attributes
    [
      {heading: "Details", attributes: [all.detect { _1[:name] == "name" }]},
      {heading: nil, attributes: [all.detect { _1[:name] == "description" }]}
    ]
  end

  before do
    with_controller_class(Admin::EventsController) do
      form = Alchemy::Forms::Builder.new(:event, Event.new, vc_test_controller.view_context, {})
      render_inline(described_class.with_collection(groups, form:))
    end
  end

  it "renders each group with its fields" do
    expect(page).to have_css("fieldset.resource-form-group", count: 1)
    expect(page).to have_css("fieldset.resource-form-group #event_name")
    expect(page).to have_css("#event_description")
    expect(page).to_not have_css("fieldset #event_description")
  end
end
