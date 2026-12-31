# frozen_string_literal: true

require "rails_helper"
require "alchemy/test_support/shared_publishable_examples"

describe Alchemy::PageVersion do
  it { is_expected.to belong_to(:page) }
  it { is_expected.to have_many(:elements) }

  it { is_expected.to have_db_column(:title).of_type(:string) }
  it { is_expected.to have_db_column(:meta_description).of_type(:text) }
  it { is_expected.to have_db_column(:meta_keywords).of_type(:text) }

  let(:page) { create(:alchemy_page) }

  it_behaves_like("being publishable", :alchemy_page_version)

  describe "when saved" do
    let(:page_version) { build(:alchemy_page_version) }
    let(:page) { page_version.page }

    it "touches the page" do
      expect { page_version.save }.to change(page, :updated_at)
    end
  end

  describe "#set_title_from_page" do
    let(:page) { create(:alchemy_page, name: "My Page Name") }

    context "when title is blank" do
      it "sets title from page name" do
        page_version = page.versions.create!(title: nil)
        expect(page_version.title).to eq("My Page Name")
      end

      it "sets title from page name when title is empty string" do
        page_version = page.versions.create!(title: "")
        expect(page_version.title).to eq("My Page Name")
      end
    end

    context "when title is already set" do
      it "does not override the title" do
        page_version = page.versions.create!(title: "Custom Title")
        expect(page_version.title).to eq("Custom Title")
      end
    end
  end

  describe "dependent element destruction" do
    let!(:parent_element) { create(:alchemy_element, :with_nestable_elements, :with_ingredients) }
    let!(:nested_element) { parent_element.nested_elements.first }
    let!(:normal_element) { create(:alchemy_element, :with_ingredients) }

    let(:page_version) { create(:alchemy_page_version) }

    before do
      Alchemy::Element.update_all(page_version_id: page_version.id)
    end

    it "deletes all elements along with the page version" do
      page_version.destroy!
      expect(Alchemy::Element.count).to be_zero
      expect(Alchemy::Ingredient.count).to be_zero
    end
  end

  describe "#element_repository" do
    let(:page_version) { create(:alchemy_page_version, :with_elements) }
    subject { page_version.element_repository }

    it "is an element repository containing the pages elements" do
      expect(Alchemy::ElementsRepository).to receive(:new).with(page_version.elements).and_call_original
      expect(subject).to be_a(Alchemy::ElementsRepository)
    end

    it "memoizes the repository so nested rendering reuses one in-memory load" do
      expect(page_version.element_repository).to be(page_version.element_repository)
    end
  end

  describe "#draft?" do
    it "is true without a public_on date" do
      expect(build(:alchemy_page_version)).to be_draft
    end

    it "is false for a published version" do
      expect(build(:alchemy_page_version, :published)).not_to be_draft
    end

    it "is false for a scheduled version" do
      expect(build(:alchemy_page_version, public_on: 1.day.from_now)).not_to be_draft
    end

    it "is false for an expired version" do
      expect(build(:alchemy_page_version, public_on: 2.days.ago, public_until: 1.day.ago)).not_to be_draft
    end
  end
end
