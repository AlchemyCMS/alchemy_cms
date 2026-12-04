# frozen_string_literal: true

require "rails_helper"
require "alchemy/test_support/shared_publishable_examples"

module Alchemy
  describe Element do
    it { is_expected.to belong_to(:page_version) }
    it { is_expected.to have_one(:page).through(:page_version) }
    it { is_expected.to have_one(:language).through(:page) }

    describe "validations" do
      describe "page_version must match parent" do
        let(:page_version) { create(:alchemy_page_version) }
        let(:other_page_version) { create(:alchemy_page_version) }
        let(:parent) { create(:alchemy_element, name: "slider", page_version: page_version) }

        it "is valid when page_version matches parent's page_version" do
          element = build(:alchemy_element, name: "slide", parent_element: parent, page_version: page_version)
          expect(element).to be_valid
        end

        it "is invalid when page_version differs from parent's page_version" do
          element = build(:alchemy_element, name: "slide", parent_element: parent, page_version: other_page_version)
          expect(element).not_to be_valid
          expect(element.errors[:page_version_id]).to include("must be the same as the parent element's page version")
        end

        it "is valid for root elements (no parent)" do
          element = build(:alchemy_element, page_version: page_version)
          expect(element).to be_valid
        end
      end
    end

    # to prevent memoization
    before { ElementDefinition.instance_variable_set(:@definitions, nil) }

    # ClassMethods

    describe ".new" do
      it "should initialize an element by name from scratch" do
        el = Element.new(name: "article")
        expect(el).to be_an(Alchemy::Element)
        expect(el.name).to eq("article")
      end

      it "should raise an error if the given name is not defined in the elements.yml" do
        expect {
          Element.new(name: "foobar")
        }.to raise_error(ElementDefinitionError)
      end

      it "should merge given attributes into defined ones" do
        el = Element.new(name: "article", page_version_id: 1)
        expect(el.page_version_id).to eq(1)
      end

      it "should not have forbidden attributes from definition" do
        el = Element.new(name: "article")
        expect(el.ingredients).to eq([])
      end

      it "copies definition attributes the element has" do
        el = Element.new(name: "header")
        expect(el).to have_attributes(name: "header", unique: true, fixed: false)
      end

      context "when the definition has an attribute the element does not have" do
        let(:definition_class) do
          stub_const("CustomElementDefinition", Class.new(ElementDefinition) { attribute :custom_app_setting })
        end

        let(:definition) do
          definition_class.new(ElementDefinition.get("article").attributes.merge("custom_app_setting" => "foo"))
        end

        before do
          allow(Element).to receive(:definition_by_name).and_call_original
          allow(Element).to receive(:definition_by_name).with("article").and_return(definition)
        end

        it "builds the element" do
          el = Element.new(name: "article")
          expect(el.name).to eq("article")
        end

        it "creates the element" do
          el = Element.create!(name: "article", page_version: create(:alchemy_page_version))
          expect(el).to be_persisted
        end
      end
    end

    describe "FORBIDDEN_DEFINITION_ATTRIBUTES" do
      it "is deprecated" do
        expect(Alchemy::Deprecation).to receive(:warn).with(/FORBIDDEN_DEFINITION_ATTRIBUTES/, anything)
        expect(Element::FORBIDDEN_DEFINITION_ATTRIBUTES.include?("ingredients")).to be(true)
      end
    end

    describe ".create" do
      let(:page_version) { build(:alchemy_page_version) }

      subject(:element) do
        described_class.create(page_version: page_version, name: "article", autogenerate_ingredients: true)
      end

      context "if autogenerate_ingredients set to false" do
        subject(:element) do
          described_class.create(
            page_version: page_version,
            name: "article",
            autogenerate_ingredients: false
          )
        end

        it "does not create ingredients" do
          expect(element.ingredients).to be_empty
        end
      end

      context "if autogenerate is given in definition" do
        subject(:element) do
          described_class.create(page_version: page_version, name: "slider")
        end

        it "creates nested elements" do
          expect(element.nested_elements).to match_array([
            an_instance_of(Alchemy::Element)
          ])
        end

        it "sets parent elements page_version" do
          expect(element.nested_elements.map(&:page_version_id)).to eq([
            element.page_version_id
          ])
        end

        context "if element name is not a nestable element" do
          subject(:element) do
            described_class.create(
              page_version: page_version,
              name: "slider"
            )
          end

          before do
            allow(ElementDefinition).to receive(:get).with("slider") do
              ElementDefinition.new(
                name: "slider",
                nestable_elements: ["foo"],
                autogenerate: ["bar"]
              )
            end
          end

          it "logs error warning" do
            expect(Alchemy::Logger).to \
              receive(:warn).with("Element 'bar' not a nestable element for 'slider'. Skipping!")
            element
          end

          it "skips element" do
            expect(element.nested_elements).to be_empty
          end
        end

        context "if autogenerate_nested_elements set to false" do
          subject(:element) do
            described_class.create(
              page_version: page_version,
              name: "slider",
              autogenerate_nested_elements: false
            )
          end

          it "does not create ingredients" do
            expect(element.ingredients).to be_empty
          end
        end
      end

      context "with warning in definition" do
        let(:element) do
          Alchemy::Element.new(name: "element_with_warning")
        end

        it "creates element" do
          expect { element.save }.to_not raise_error
        end
      end
    end

    describe ".copy" do
      subject { Element.copy(element) }

      let(:element) do
        create(:alchemy_element, :with_ingredients, tag_list: "red, yellow")
      end

      it "should not create ingredients from scratch" do
        expect(subject.ingredients.count).to eq(element.ingredients.count)
      end

      context "with differences" do
        let(:new_page_version) { create(:alchemy_page_version) }
        subject(:copy) { Element.copy(element, {page_version_id: new_page_version.id}) }

        it "should create a new record with all attributes of source except given differences" do
          expect(copy.page_version_id).to eq(new_page_version.id)
        end
      end

      it "should make copies of all ingredients of source" do
        expect(subject.ingredients).not_to be_empty
        expect(subject.ingredients.pluck(:id)).not_to eq(element.ingredients.pluck(:id))
      end

      it "the copy should include source element tags" do
        expect(subject.tag_list).to eq(element.tag_list)
      end

      context "with nested elements" do
        let(:element) do
          create(:alchemy_element, :with_ingredients, :with_nestable_elements, {
            tag_list: "red, yellow",
            page: create(:alchemy_page)
          })
        end

        before do
          element.nested_elements << create(:alchemy_element, name: "slide")
        end

        it "should copy nested elements" do
          expect(subject.nested_elements).to_not be_empty
        end

        context "copy to new page version" do
          let(:new_page_version) { create(:alchemy_page_version) }

          subject(:new_element) do
            Element.copy(element, {page_version_id: new_page_version.id})
          end

          it "should set page_version id to new page_version's id" do
            new_element.nested_elements.each do |nested_element|
              expect(nested_element.page_version_id).to eq(new_page_version.id)
            end
          end
        end

        context "copy to new page version" do
          let(:public_version) do
            element.page.versions.create!(public_on: Time.current)
          end

          subject(:new_element) do
            Element.copy(element, {page_version_id: public_version.id})
          end

          it "sets page_version id" do
            new_element.nested_elements.each do |nested_element|
              expect(nested_element.page_version_id).to eq(public_version.id)
            end
          end
        end
      end
    end

    describe ".definitions" do
      subject(:definitions) { Element.definitions }

      it "should allow erb generated elements" do
        expect(Element.definitions.map(&:name)).to include("erb_element")
      end

      describe "with a YAML file" do
        before do
          allow(ElementDefinition).to receive(:definitions_file_exist?) { true }
          allow(ElementDefinition).to receive(:definitions_file) { yaml }
        end

        context "including a symbol" do
          let(:yaml) do
            <<~YAML
              - name: article
                ingredients:
                  - role: text
                    type: Text
                    default: :lorem_ipsum
            YAML
          end

          it "returns the definition without error" do
            expect { definitions }.to_not raise_error
          end
        end

        context "including a Date" do
          let(:yaml) do
            <<~YAML
              - name: article
                ingredients:
                  - role: date
                    type: Datetime
                    default: 2017-12-24
            YAML
          end

          it "returns the definition without error" do
            expect { definitions }.to_not raise_error
          end
        end

        context "including a Regex" do
          let(:yaml) do
            <<~YAML
              - name: article
                ingredients:
                  - role: email
                    type: Text
                    validate:
                      - format: !ruby/regexp '/\A[^@\s]+@([^@\s]+.)+[^@\s]+\z/'
            YAML
          end

          it "returns the definition without error" do
            expect { definitions }.to_not raise_error
          end
        end
      end

      context "without existing yml files" do
        before do
          allow(ElementDefinition).to receive(:definitions_file_exist?) { false }
        end

        it "should raise an error" do
          expect { definitions }.to raise_error(LoadError)
        end
      end

      context "without any definitions in elements.yml" do
        before do
          allow(ElementDefinition).to receive(:definitions_file) { "" }
        end

        it "should return an empty array" do
          expect(definitions).to eq([])
        end
      end
    end

    describe ".definitions_repository=" do
      let(:dummy_repo) { Class.new }

      it "should be able to set another repository class" do
        expect(Element.definitions_repository = dummy_repo).to eq(dummy_repo)
      end

      after { Element.instance_variable_set(:@_definitions_repository, nil) }
    end

    describe ".display_name_for" do
      it "should return the translation for the given name" do
        expect(Alchemy).to receive(:t).with("subheadline", scope: "element_names", default: "Subheadline").and_return("Überschrift")
        expect(Element.display_name_for("subheadline")).to eq("Überschrift")
      end

      it "should return the humanized name if no translation found" do
        expect(Element.display_name_for("not_existing_one")).to eq("Not existing one")
      end
    end

    describe ".excluded" do
      it "should return all elements but excluded ones" do
        create(:alchemy_element, name: "article")
        create(:alchemy_element, name: "article")
        excluded = create(:alchemy_element, name: "claim")
        expect(Element.excluded(["claim"])).not_to include(excluded)
      end
    end

    describe ".named" do
      it "should return all elements by name" do
        element_1 = create(:alchemy_element, name: "article")
        element_2 = create(:alchemy_element, name: "headline")
        elements = Element.named(["article"])
        expect(elements).to include(element_1)
        expect(elements).to_not include(element_2)
      end
    end

    describe ".fixed" do
      let!(:fixed_element) { create(:alchemy_element, :fixed) }
      let!(:element) { create(:alchemy_element) }

      it "should return all elements that are fixed" do
        expect(Element.fixed).to match_array([
          fixed_element
        ])
      end
    end

    describe ".unfixed" do
      let!(:fixed_element) { create(:alchemy_element, :fixed) }
      let!(:element) { create(:alchemy_element) }

      it "should return all elements that are not fixed" do
        expect(Element.unfixed).to match_array([
          element
        ])
      end
    end

    describe ".published" do
      it "should return all public elements" do
        element_1 = create(:alchemy_element, public: true)
        element_2 = create(:alchemy_element, public: false)
        elements = Element.published
        expect(elements).to include(element_1)
        expect(elements).to_not include(element_2)
      end
    end

    describe ".folded" do
      it "returns all folded elements" do
        element_1 = create(:alchemy_element, folded: true)
        element_2 = create(:alchemy_element, folded: false)
        elements = Element.folded
        expect(elements).to include(element_1)
        expect(elements).to_not include(element_2)
      end
    end

    describe ".expanded" do
      it "returns all expanded elements" do
        element_1 = create(:alchemy_element, folded: false)
        element_2 = create(:alchemy_element, folded: true)
        elements = Element.expanded
        expect(elements).to include(element_1)
        expect(elements).to_not include(element_2)
      end
    end

    describe ".not_nested" do
      subject { Element.not_nested }

      let!(:element_1) { create(:alchemy_element) }
      let!(:element_2) { create(:alchemy_element, :nested) }

      it "returns all not nested elements" do
        is_expected.to match_array([element_1, element_2.parent_element])
      end
    end

    describe ".all_from_clipboard_for_page" do
      let(:element_1) { create(:alchemy_element, page_version: page.draft_version) }
      let(:element_2) { create(:alchemy_element, name: "news", page_version: page.draft_version) }
      let(:page) { create(:alchemy_page, :public) }
      let(:clipboard) { [{"id" => element_1.id.to_s}, {"id" => element_2.id.to_s}] }

      before do
        allow(Element).to receive(:all_from_clipboard).and_return(
          Element.where(id: [element_1, element_2].map(&:id))
        )
      end

      it "return all elements from clipboard that could be placed on page" do
        elements = Element.all_from_clipboard_for_page(clipboard, page)
        expect(elements).to eq([element_1])
        expect(elements).not_to eq([element_2])
      end

      context "page nil" do
        it "returns empty array" do
          expect(Element.all_from_clipboard_for_page(clipboard, nil)).to eq([])
        end
      end

      context "clipboard nil" do
        it "returns empty array" do
          expect(Element.all_from_clipboard_for_page(nil, page)).to eq([])
        end
      end
    end

    describe ".all_from_clipboard_for_parent_element" do
      subject { Element.all_from_clipboard_for_parent_element(clipboard, parent_element) }

      let(:element_1) { create(:alchemy_element) }
      let(:element_2) { create(:alchemy_element, name: "slide") }
      let(:clipboard) { [{"id" => element_1.id.to_s}, {"id" => element_2.id.to_s}] }
      let(:parent_element) { create :alchemy_element, name: "slider" }

      before do
        allow(Element).to receive(:all_from_clipboard).and_return(
          Element.where(id: [element_1, element_2].map(&:id))
        )
      end

      it "returns all elements from clipboard that can be nested in the parent element" do
        expect(subject).to match_array [element_2]
      end

      context "when clipboard nil" do
        let(:clipboard) { nil }

        it { is_expected.to be_empty }
      end

      context "when parent_element nil" do
        let(:parent_element) { nil }

        it { is_expected.to be_empty }
      end
    end

    # InstanceMethods

    it_behaves_like("being publishable", :alchemy_element)

    describe "#definition" do
      context "if the element name could not be found in the definition file" do
        let(:element) { build_stubbed(:alchemy_element, name: "notexisting") }

        it "it logs a warning." do
          expect(Alchemy::Logger).to receive(:warn)
          element.definition
        end

        it "it returns empty definition." do
          expect(element.definition).to be_an(Alchemy::ElementDefinition)
          expect(element.definition.name).to be_nil
        end
      end

      context "if the element name exists in definition file" do
        let(:element) { build_stubbed(:alchemy_element) }

        it "it returns the element definition." do
          expect(element.definition.name).to eq("article")
        end
      end
    end

    describe "#display_name" do
      let(:element) { Element.new(name: "article") }

      it "should call .display_name_for" do
        expect(Element).to receive(:display_name_for).with(element.name)
        element.display_name
      end
    end

    describe "#display_name_with_preview_text" do
      let(:element) { build_stubbed(:alchemy_element, name: "Foo") }

      it "returns a string with display name and preview text" do
        allow(element).to receive(:preview_text).and_return("Fula")
        expect(element.display_name_with_preview_text).to eq("Foo: Fula")
      end
    end

    describe "#preview_text" do
      let(:element) { build_stubbed(:alchemy_element) }

      context "with element having ingredients" do
        let(:element) { build_stubbed(:alchemy_element, :with_ingredients) }

        let(:ingredient) do
          mock_model(Ingredients::Text, role: "foo", preview_text: "Ingredient 1", preview_ingredient?: false)
        end

        let(:ingredient_2) do
          mock_model(Ingredients::Text, role: "intro", preview_text: "Ingredient 2", preview_ingredient?: false)
        end

        let(:ingredients) { [] }

        let(:preview_ingredient) do
          mock_model(Ingredients::Text, role: "bar", preview_text: "Preview Ingredient", preview_ingredient?: true)
        end

        before do
          allow(element).to receive(:ingredients).and_return(ingredients)
        end

        context "without an ingredient marked as preview" do
          let(:ingredients) { [ingredient, ingredient_2] }

          it "returns the preview text of first ingredient found" do
            expect(ingredient_2).to receive(:preview_text).with(60)
            element.preview_text
          end
        end

        context "with an ingredient marked as preview" do
          let(:ingredients) { [ingredient, preview_ingredient] }

          it "should return the preview_text of this ingredient" do
            expect(preview_ingredient).to receive(:preview_text).with(60)
            element.preview_text
          end
        end

        context "without any ingredients present" do
          it "should return nil" do
            expect(element.preview_text).to be_nil
          end
        end
      end

      context "with nested elements" do
        before do
          allow(element).to receive(:all_nested_elements) { [nested_element] }
        end

        context "when parent element has ingredients" do
          let(:element) { build_stubbed(:alchemy_element, :with_ingredients) }

          let(:nested_element) do
            build_stubbed(:alchemy_element, :with_ingredients, name: "slide")
          end

          let(:ingredient) do
            mock_model(Ingredients::Text, element: element, role: "intro", preview_text: "Ingredient 1", preview_ingredient?: false)
          end

          before do
            allow(element).to receive(:ingredients) { [ingredient] }
          end

          it "returns the preview text from the parent element" do
            expect(ingredient).to receive(:preview_text)
            expect(element.preview_text)
          end
        end

        context "when parent element has no ingredients but nestable element has" do
          let(:element) { build_stubbed(:alchemy_element, :with_ingredients) }
          let(:nested_element) { build_stubbed(:alchemy_element, :with_ingredients) }

          let(:ingredient) do
            mock_model(Ingredients::Text, role: "intro", preview_text: "Ingredient 1", preview_ingredient?: false)
          end

          before do
            allow(element).to receive(:ingredients) { [] }
            allow(nested_element).to receive(:ingredients) { [ingredient] }
          end

          it "returns the preview text from the first nested element" do
            expect(ingredient).to receive(:preview_text)
            expect(element.preview_text)
          end
        end
      end
    end

    describe "previous and next elements." do
      let(:page) { create(:alchemy_page, :public, :language_root) }

      before(:each) do
        @element1 = create(:alchemy_element, page: page, page_version: page.public_version, name: "headline")
        @element2 = create(:alchemy_element, page: page, page_version: page.public_version)
        @element3 = create(:alchemy_element, page: page, page_version: page.public_version, name: "text")
      end

      describe "#prev" do
        it "should return previous element on same page version" do
          expect(@element3.prev).to eq(@element2)
        end

        context "with name as parameter" do
          it "should return previous of this kind" do
            expect(@element3.prev("headline")).to eq(@element1)
          end
        end
      end

      describe "#next" do
        it "should return next element on same page version" do
          expect(@element2.next).to eq(@element3)
        end

        context "with name as parameter" do
          it "should return next of this kind" do
            expect(@element1.next("text")).to eq(@element3)
          end
        end
      end
    end

    describe "#folded_parent_element_ids" do
      let(:page) { create(:alchemy_page) }

      let!(:element1) { create(:alchemy_element, page_version: page.draft_version, name: "slider", folded: true, autogenerate_nested_elements: false) }
      let!(:element2) { create(:alchemy_element, page_version: page.draft_version, name: "slide", folded: true, parent_element: element1) }
      let!(:element3) { create(:alchemy_element, page_version: page.draft_version, name: "slide", parent_element: element2) }

      it "returns folded parent element ids from immediate parent to root" do
        expect(element3.folded_parent_element_ids).to eq([element2.id, element1.id])
      end

      it "returns empty array for root element" do
        expect(element1.folded_parent_element_ids).to eq([])
      end

      it "returns single parent for first-level nested element" do
        expect(element2.folded_parent_element_ids).to eq([element1.id])
      end

      it "skips already expanded parents" do
        element2.update_columns(folded: false)
        expect(element3.folded_parent_element_ids).to eq([element1.id])
      end

      it "returns empty array when all parents are expanded" do
        element1.update_columns(folded: false)
        element2.update_columns(folded: false)
        expect(element3.folded_parent_element_ids).to eq([])
      end
    end

    describe ".after_update" do
      let(:element) { create(:alchemy_element, page_version: page_version) }

      let(:page_version) do
        create(:alchemy_page_version).tap do |page_version|
          page_version.update_column(:updated_at, 3.hours.ago)
        end
      end

      it "touches the page_version" do
        expect { element.save }.to change { page_version.updated_at }
      end

      context "with touchable pages" do
        let(:touchable_page) do
          create(:alchemy_page).tap do |page|
            page.update_column(:updated_at, 3.hours.ago)
          end
        end

        it "updates their timestamps" do
          expect(element).to receive(:touchable_pages) { [touchable_page] }
          expect { element.save }.to change { touchable_page.updated_at }
        end
      end
    end

    describe "#taggable?" do
      let(:element) { build(:alchemy_element) }

      context "definition has 'taggable' key with true value" do
        it "should return true" do
          expect(element).to receive(:definition) do
            ElementDefinition.new(
              name: "article",
              taggable: true
            )
          end
          expect(element.taggable?).to be(true)
        end
      end

      context "definition has 'taggable' key with foo value" do
        it "should return false" do
          expect(element).to receive(:definition) do
            ElementDefinition.new(
              name: "article",
              taggable: "foo"
            )
          end
          expect(element.taggable?).to be(true)
        end
      end

      context "definition has no 'taggable' key" do
        it "should return false" do
          expect(element).to receive(:definition) do
            ElementDefinition.new(name: "article")
          end
          expect(element.taggable?).to be(false)
        end
      end
    end

    describe "#compact?" do
      subject { element.compact? }

      let(:element) { build(:alchemy_element) }

      before do
        expect(element).to receive(:definition) { definition }
      end

      context "definition has 'compact' key with true value" do
        let(:definition) { ElementDefinition.new(compact: true) }
        it { is_expected.to be(true) }
      end

      context "definition has 'compact' key with foo value" do
        let(:definition) { ElementDefinition.new(compact: "foo") }
        it { is_expected.to be(true) }
      end

      context "definition has no 'compact' key" do
        let(:definition) { ElementDefinition.new(name: "article") }
        it { is_expected.to be(false) }
      end
    end

    describe "#deprecated?" do
      subject { element.deprecated? }

      let(:element) { build(:alchemy_element) }

      before do
        expect(element).to receive(:definition) { definition }
      end

      context "definition has 'deprecated' key with true value" do
        let(:definition) { ElementDefinition.new(deprecated: true) }
        it { is_expected.to be(true) }
      end

      context "definition has 'deprecated' key with foo value" do
        let(:definition) { ElementDefinition.new(deprecated: "This is deprecated") }
        it { is_expected.to be(true) }
      end

      context "definition has no 'deprecated' key" do
        let(:definition) { ElementDefinition.new(name: "article") }
        it { is_expected.to be(false) }
      end
    end

    describe "#to_partial_path" do
      it do
        expect(Element.new(name: "article").to_partial_path).to eq("alchemy/elements/article")
      end
    end

    describe "#nestable_elements" do
      let(:element) { Element.new }

      subject { element.nestable_elements }

      context "with nestable_elements defined" do
        before do
          allow(element).to receive(:definition) do
            ElementDefinition.new(
              nestable_elements: %w[news article]
            )
          end
        end

        it "returns an array containing all available nested element names" do
          is_expected.to eq %w[news article]
        end
      end

      context "without nestable_elements defined" do
        before do
          allow(element).to receive(:definition) do
            ElementDefinition.new
          end
        end

        it "returns an empty array" do
          is_expected.to eq []
        end
      end
    end

    describe "#all_nested_elements" do
      subject { element.all_nested_elements }

      let!(:page) { create(:alchemy_page) }
      let!(:element) { create(:alchemy_element, page: page) }
      let!(:nested_element) { create(:alchemy_element, parent_element: element, page: page) }

      it "returns nested elements" do
        expect(subject).to eq([nested_element])
      end

      context "with hidden nested elements" do
        let!(:hidden_nested_element) do
          create(:alchemy_element, parent_element: element, page: page, public: false)
        end

        it "includes them" do
          expect(subject).to include(hidden_nested_element)
        end
      end
    end

    describe "#nested_elements" do
      subject { element.nested_elements }

      context "with nestable_elements defined" do
        let!(:page_version) { create(:alchemy_page_version) }
        let!(:element) { create(:alchemy_element, page_version: page_version) }
        let!(:nested_element) { create(:alchemy_element, parent_element: element, page_version: page_version) }

        it "returns nested elements" do
          expect(subject).to contain_exactly(nested_element)
        end

        context "with hidden nested elements" do
          let!(:hidden_nested_element) do
            create(:alchemy_element, parent_element: element, page_version: page_version, public: false)
          end

          it "does not include them" do
            element.reload # necessary since Rails 6.1
            expect(subject).to contain_exactly(nested_element)
          end
        end
      end
    end

    context "with parent element" do
      let!(:parent_element) { create(:alchemy_element, :with_nestable_elements) }
      let!(:element) { create(:alchemy_element, name: "slide", parent_element: parent_element) }

      it "touches parent after update" do
        parent_element.update_column(:updated_at, 3.days.ago)
        expect { element.update!(public: false) }.to change(parent_element, :updated_at)
      end
    end
  end

  describe "destroy callbacks" do
    let(:element) { create(:alchemy_element) }
    let!(:nested_element_1) { create(:alchemy_element, parent_element: element) }
    let!(:nested_element_2) { create(:alchemy_element, parent_element: nested_element_1) }
    let!(:nested_element_3) { create(:alchemy_element, parent_element: nested_element_2) }

    it "destroys all the nested elements quickly" do
      expect(Alchemy::DeleteElements).to receive(:new).with(
        [nested_element_1, nested_element_2, nested_element_3]
      ).and_call_original
      element.reload.destroy!
    end
  end
end
