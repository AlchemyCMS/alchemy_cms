# frozen_string_literal: true

require "rails_helper"
require "alchemy/tasks/tidy"

RSpec.describe Alchemy::Tidy::ElementsWithoutPosition do
  let(:page_version) { create(:alchemy_page_version) }

  let!(:trashed_element) do
    create(:alchemy_element, page_version:, public_on: nil).tap { _1.update_column(:position, nil) }
  end

  let!(:published_element) do
    create(:alchemy_element, page_version:).tap { _1.update_column(:position, nil) }
  end

  let!(:expired_element) do
    create(:alchemy_element, page_version:, public_on: 2.days.ago, public_until: 1.day.ago).tap { _1.update_column(:position, nil) }
  end

  before do
    create(:alchemy_element, page_version:)
    create(:alchemy_element, page_version:, public_on: nil)
  end

  describe ".trashed" do
    it "returns elements without a position and publication date" do
      expect(described_class.trashed).to eq([trashed_element])
    end
  end

  describe ".published" do
    it "returns elements without a position that have a publication date" do
      expect(described_class.published).to match_array([published_element, expired_element])
    end
  end
end
