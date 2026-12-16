# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Ingredients::RichtextView, type: :component do
  let(:element) { build(:alchemy_element, name: "all_you_can_eat") }
  let(:ingredient) { Alchemy::Ingredients::Richtext.new(role: "richtext", value: "<h1>Lorem ipsum dolor sit amet</h1> <p>consectetur adipiscing elit.</p>", data: {stripped_body: "Lorem ipsum dolor sit amet consectetur adipiscing elit."}, element: element) }
  let(:options) { {} }

  subject do
    render_inline described_class.new(ingredient, **options)
    page
  end

  it "renders the html body" do
    is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
    is_expected.to have_selector("p")
  end

  context "with options[:plain_text] true" do
    let(:options) { {plain_text: true} }

    it "renders the plain text body" do
      is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
      is_expected.to_not have_selector("h1")
    end
  end

  context "with ingredient.settings[:plain_text] true" do
    before do
      allow(ingredient).to receive(:settings).and_return({plain_text: true})
    end

    it "renders the text body" do
      is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
      is_expected.to_not have_selector("h1")
    end

    context "but options[:plain_text] false" do
      let(:options) { {plain_text: false} }

      it "renders the plain text body" do
        is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
        is_expected.to have_selector("p")
      end
    end
  end

  context "without ingredient.settings[:sanitizer]" do
    it "derives the allowed markup from the tinymce toolbar" do
      is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
      is_expected.to_not have_selector("h1")
      is_expected.to have_selector("p")
    end
  end

  context "with a custom richtext sanitizer" do
    before do
      stub_const("Custom::Sanitizer", Class.new {
        def initialize(_ingredient) = nil

        def sanitize(_html) = "<b>custom</b>"
      })
      stub_alchemy_config(richtext_sanitizer: Custom::Sanitizer)
    end

    it "uses the configured sanitizer class" do
      is_expected.to have_selector("b", text: "custom")
    end
  end

  context "with ingredient.settings[:sanitizer]" do
    before do
      allow(ingredient).to receive(:settings).and_return({sanitizer: {tags: ["p"]}})
    end

    it "renders only the allowed tags" do
      is_expected.to have_content("Lorem ipsum dolor sit amet consectetur adipiscing elit.")
      is_expected.to_not have_selector("h1")
      is_expected.to have_selector("p")
    end

    it "applies the current settings, even if the ingredient was not saved since" do
      allow(ingredient).to receive(:settings).and_return({sanitizer: {tags: ["h1"]}})
      is_expected.to have_selector("h1")
      is_expected.to_not have_selector("p")
    end
  end
end
