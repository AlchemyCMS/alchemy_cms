require "rails_helper"

RSpec.describe Alchemy::Page::EtagGenerator do
  let(:generator) { described_class.new(page) }
  let(:page) { create(:alchemy_page, :public) }

  describe "#call" do
    subject { generator.call }

    it "includes the page" do
      expect(subject).to include(page)
    end

    it "includes published elements ids" do
      expected = page.public_version.elements.published.order(:id).pluck(:id)
      expect(subject[1]).to eq(expected)
    end

    context "with a current user" do
      let(:user) { build(:alchemy_dummy_user) }

      before { Alchemy::Current.user = user }
      after { Alchemy::Current.user = nil }

      it "includes the current user" do
        expect(subject).to include(user)
      end
    end

    context "with a context" do
      let(:context) { Alchemy::PagesController.new }

      subject { generator.call(context) }

      it "does not include the context itself" do
        expect(subject).not_to include(context)
      end

      it "exposes the context so subclasses can derive state from it" do
        subclass = Class.new(described_class) do
          def call(context = nil)
            super + [self.context.class.name]
          end
        end
        expect(subclass.new(page).call(context).last).to eq("Alchemy::PagesController")
      end
    end

    context "when element becomes published" do
      let!(:scheduled_element) do
        create(:alchemy_element, page_version: page.public_version, public_on: 1.hour.from_now)
      end

      it "changes the etag when element becomes visible", :aggregate_failures do
        etag_before = subject[1]
        travel 2.hours do
          etag_after = generator.call[1]
          expect(etag_after).not_to eq(etag_before)
        end
      end
    end

    context "when one element replaces another" do
      let!(:default_header) do
        create(:alchemy_element, page_version: page.public_version, public_on: 1.day.ago, public_until: 1.hour.from_now)
      end

      let!(:seasonal_header) do
        create(:alchemy_element, page_version: page.public_version, public_on: 1.hour.from_now)
      end

      it "changes the etag even when published element count stays the same", :aggregate_failures do
        etag_before = subject[1]
        expect(etag_before.length).to eq(1)

        travel 2.hours do
          etag_after = generator.call[1]
          expect(etag_after.length).to eq(1)
          expect(etag_after).not_to eq(etag_before)
        end
      end
    end

    context "when the related object of an element's ingredient changes" do
      let(:related_object) { create(:alchemy_page) }

      before do
        create(:alchemy_element,
          page_version: page.public_version,
          ingredients: [Alchemy::Ingredients::Page.create(related_object:, role: "page")])
        page.public_version.update_column(:updated_at, 1.day.ago)
      end

      it "changes the etag" do
        etag_before = ActiveSupport::Cache.expand_cache_key(generator.call)
        Alchemy::InvalidateElementsCacheJob.perform_now(related_object.class.name, related_object.id)
        etag_after = ActiveSupport::Cache.expand_cache_key(described_class.new(page.reload).call)
        expect(etag_after).not_to eq(etag_before)
      end
    end
  end
end
