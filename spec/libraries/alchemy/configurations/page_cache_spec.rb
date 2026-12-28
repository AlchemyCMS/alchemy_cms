# frozen_string_literal: true

require "rails_helper"

RSpec.describe Alchemy::Configurations::PageCache do
  subject(:page_cache) { described_class.new }

  describe "#etag_generator" do
    it "defaults to the core page etag generator" do
      expect(page_cache.etag_generator).to eq(Alchemy::Page::EtagGenerator)
    end

    it "can be overridden with a custom generator class" do
      stub_const("Custom::EtagGenerator", Class.new)
      page_cache.etag_generator = "Custom::EtagGenerator"
      expect(page_cache.etag_generator).to eq(Custom::EtagGenerator)
    end
  end
end
