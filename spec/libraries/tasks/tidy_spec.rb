# frozen_string_literal: true

require "rails_helper"
require "alchemy/tasks/tidy"

RSpec.describe Alchemy::Tidy do
  describe ".remove_duplicate_legacy_urls" do
    let(:page) { create(:alchemy_page) }

    it "removes duplicate legacy URLs keeping the latest" do
      duplicate = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")
      original = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")

      described_class.remove_duplicate_legacy_urls

      expect(Alchemy::LegacyPageUrl.where(id: original.id)).to exist
      expect(Alchemy::LegacyPageUrl.where(id: duplicate.id)).not_to exist
    end

    it "does not remove unique legacy URLs" do
      original = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")
      other_original = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-other-page")

      described_class.remove_duplicate_legacy_urls

      expect(Alchemy::LegacyPageUrl.where(id: [original.id, other_original.id]).count).to eq(2)
    end

    it "removes all duplicates when more than two exist" do
      duplicate_one = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")
      duplicate_two = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")
      original = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")

      described_class.remove_duplicate_legacy_urls

      expect(Alchemy::LegacyPageUrl.where(id: original.id)).to exist
      expect(Alchemy::LegacyPageUrl.where(id: [duplicate_one.id, duplicate_two.id]).count).to eq(0)
    end

    it "handles duplicates across different pages" do
      other_page = create(:alchemy_page)
      original = Alchemy::LegacyPageUrl.create!(page: page, urlname: "my-page")
      other_original = Alchemy::LegacyPageUrl.create!(page: other_page, urlname: "my-page")

      described_class.remove_duplicate_legacy_urls

      expect(Alchemy::LegacyPageUrl.where(id: [original.id, other_original.id]).count).to eq(2)
    end
  end

  describe ".remove_deprecated_columns" do
    subject { described_class.remove_deprecated_columns }

    let(:connection) { ActiveRecord::Base.connection }

    before do
      allow(connection).to receive(:column_exists?).and_return(false)
      allow(connection).to receive(:remove_column)
    end

    context "with deprecated columns left" do
      before do
        allow(connection).to receive(:column_exists?).with(:alchemy_pages, "title").and_return(true)
        allow(connection).to receive(:column_exists?).with(:alchemy_elements, "public").and_return(true)
      end

      it "removes only the existing ones" do
        subject
        expect(connection).to have_received(:remove_column).with(:alchemy_pages, "title")
        expect(connection).to have_received(:remove_column).with(:alchemy_elements, "public")
        expect(connection).to have_received(:remove_column).twice
      end

      it "logs how many columns it removed" do
        expect(described_class).to receive(:log).with("Deleted 2 deprecated columns")
        subject
      end
    end

    context "without deprecated columns left" do
      it "removes nothing" do
        expect(described_class).to receive(:log).with("No deprecated columns found", :skip)
        subject
        expect(connection).not_to have_received(:remove_column)
      end
    end
  end

  describe ".update_element_positions" do
    subject(:update_element_positions) { described_class.update_element_positions }

    let(:page_version) { create(:alchemy_page).draft_version }

    def positions(elements)
      elements.map { _1.reload.position }
    end

    it "moves published elements without a position to the end of their list" do
      elements = create_list(:alchemy_element, 3, page_version:)
      elements.first.update_column(:position, nil)

      expect { update_element_positions }.to output(
        /Moved element ##{elements.first.id} article to position 4 on page `#{page_version.page.name}` \(draft version\)/
      ).to_stdout
      expect(positions(elements)).to eq([4, 2, 3])
    end

    it "gives several elements of one list consecutive positions" do
      elements = create_list(:alchemy_element, 3, page_version:)
      elements.first(2).each { _1.update_column(:position, nil) }

      update_element_positions

      expect(positions(elements)).to eq([4, 5, 3])
    end

    it "does not change any other position" do
      elements = create_list(:alchemy_element, 4, page_version:)
      elements.zip([2, 2, 5, nil]) { |element, position| element.update_column(:position, position) }

      update_element_positions

      expect(positions(elements)).to eq([2, 2, 5, 6])
    end

    it "moves root elements to the end of their own list" do
      create_list(:alchemy_element, 3, :fixed, page_version:)
      elements = create_list(:alchemy_element, 3, page_version:)
      elements.last.update_column(:position, nil)

      update_element_positions

      expect(positions(elements)).to eq([1, 2, 3])
    end

    it "moves nested elements to the end of their list" do
      parent = create(:alchemy_element, :with_nestable_elements, page_version:, autogenerate_nested_elements: false)
      nested = create_list(:alchemy_element, 3, page_version:, parent_element: parent)
      nested.first.update_column(:position, nil)

      update_element_positions

      expect(positions([parent, *nested])).to eq([1, 4, 2, 3])
    end

    context "with elements on several pages" do
      let(:elements) do
        [[1, nil], [1, 2, nil], [1, nil]].map do |list_positions|
          page_version = create(:alchemy_page).draft_version
          create_list(:alchemy_element, list_positions.size, page_version:).last.tap { _1.update_column(:position, nil) }
        end
      end

      it "updates elements getting the same position at once" do
        elements

        expect { update_element_positions }.to make_database_queries(count: 2, matching: /\AUPDATE/)
        expect(positions(elements)).to eq([2, 3, 2])
      end

      it "does not change anything if an update fails" do
        elements
        updates = 0
        allow_any_instance_of(ActiveRecord::Relation).to receive(:update_all).and_wrap_original do |update_all, *args|
          raise ActiveRecord::StatementInvalid, "boom" if (updates += 1) == 2
          update_all.call(*args)
        end

        expect { update_element_positions }.to raise_error(ActiveRecord::StatementInvalid).and output(/\A\n## Updating element positions\n\z/).to_stdout
        expect(positions(elements)).to eq([nil, nil, nil])
      end
    end

    it "does not give trashed elements a position" do
      element = create(:alchemy_element, page_version:)
      trashed_element = create(:alchemy_element, page_version:, public_on: nil).tap { _1.update_column(:position, nil) }

      update_element_positions

      expect(positions([element, trashed_element])).to eq([1, nil])
    end

    it "prints if the page version is public" do
      page_version = create(:alchemy_page, :public).public_version
      create(:alchemy_element, page_version:).update_column(:position, nil)

      expect { update_element_positions }.to output(/\(public version\)/).to_stdout
    end

    context "without published elements without a position" do
      it "does not change anything" do
        elements = create_list(:alchemy_element, 2, page_version:)

        expect { update_element_positions }.to output(/No published elements without a position found/).to_stdout
        expect(positions(elements)).to eq([1, 2])
      end
    end
  end

  describe ".remove_trashed_elements" do
    subject(:remove_trashed_elements) { described_class.remove_trashed_elements }

    let(:page_version) { create(:alchemy_page_version) }

    let!(:element) { create(:alchemy_element, page_version:) }

    let!(:trashed_element) do
      create(:alchemy_element, page_version:, public_on: nil).tap { _1.update_column(:position, nil) }
    end

    it "only removes unpublished elements without a position" do
      expect { remove_trashed_elements }.to output(/Destroying 1 trashed elements/).to_stdout
      expect(Alchemy::Element.all).to eq([element])
    end

    context "with a published element without a position" do
      let!(:published_element) do
        create(:alchemy_element, page_version:).tap { _1.update_column(:position, nil) }
      end

      it "keeps and lists it" do
        expect { remove_trashed_elements }.to output(
          /Keeping 1 published elements without a position.*alchemy:tidy:element_positions.*##{published_element.id} #{published_element.name} on page "#{page_version.page.name}" \(##{page_version.page.id}\)/m
        ).to_stdout
        expect(Alchemy::Element.all).to match_array([element, published_element])
      end

      context "nested in a trashed element" do
        before { published_element.update_column(:parent_element_id, trashed_element.id) }

        it "removes it together with its parent" do
          expect { remove_trashed_elements }.to_not output(/Keeping/).to_stdout
          expect(Alchemy::Element.all).to eq([element])
        end
      end
    end

    context "without trashed elements" do
      before { trashed_element.destroy }

      it "does not remove anything" do
        expect { remove_trashed_elements }.to output(/No trashed elements found/).to_stdout
        expect(Alchemy::Element.all).to eq([element])
      end
    end
  end
end
