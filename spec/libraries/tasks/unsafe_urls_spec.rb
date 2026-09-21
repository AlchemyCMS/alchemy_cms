# frozen_string_literal: true

require "rails_helper"
require "alchemy/tasks/unsafe_urls"

RSpec.describe Alchemy::Tasks::UnsafeUrls do
  describe ".report" do
    let!(:node) do
      create(:alchemy_node, :with_url).tap do |node|
        node.update_column(:url, "javascript:alert(1)")
      end
    end

    let!(:text_ingredient) do
      create(:alchemy_ingredient_text, value: "Hello").tap do |ingredient|
        ingredient.update_column(:data, {link: "javascript:alert(1)"})
      end
    end

    let!(:link_ingredient) do
      create(:alchemy_ingredient_link).tap do |ingredient|
        ingredient.update_column(:value, "vbscript:msgbox(1)")
      end
    end

    let!(:picture_ingredient) do
      create(:alchemy_ingredient_picture).tap do |ingredient|
        ingredient.update_column(:data, {link: "data:text/html;base64,PHN2Zz4="})
      end
    end

    it "reports the node url" do
      expect(described_class.report).to include(
        {"type" => "Alchemy::Node", "id" => node.id, "attribute" => "url", "url" => "javascript:alert(1)"}
      )
    end

    it "reports the ingredient urls" do
      expect(described_class.report).to include(
        {"type" => "Alchemy::Ingredients::Text", "id" => text_ingredient.id, "attribute" => "link", "url" => "javascript:alert(1)"},
        {"type" => "Alchemy::Ingredients::Link", "id" => link_ingredient.id, "attribute" => "value", "url" => "vbscript:msgbox(1)"},
        {"type" => "Alchemy::Ingredients::Picture", "id" => picture_ingredient.id, "attribute" => "link", "url" => "data:text/html;base64,PHN2Zz4="}
      )
    end

    it "does not report records that store a safe url" do
      safe_node = create(:alchemy_node, :with_url)
      safe_text = create(:alchemy_ingredient_text, value: "Hello", data: {link: "/home"})
      safe_link = create(:alchemy_ingredient_link, value: "mailto:jane@example.com")
      safe_picture = create(:alchemy_ingredient_picture, data: {link: "#an-anchor"})
      no_link = create(:alchemy_ingredient_text, value: "Hello")

      reported = described_class.report.map { |row| [row["type"], row["id"]] }

      expect(reported).to_not include(
        ["Alchemy::Node", safe_node.id],
        ["Alchemy::Ingredients::Text", safe_text.id],
        ["Alchemy::Ingredients::Link", safe_link.id],
        ["Alchemy::Ingredients::Picture", safe_picture.id],
        ["Alchemy::Ingredients::Text", no_link.id]
      )
    end

    it "does not modify the reported records" do
      described_class.report

      expect(node.reload.url).to eq("javascript:alert(1)")
      expect(text_ingredient.reload.link).to eq("javascript:alert(1)")
      expect(link_ingredient.reload.value).to eq("vbscript:msgbox(1)")
      expect(picture_ingredient.reload.link).to eq("data:text/html;base64,PHN2Zz4=")
    end
  end
end
