# frozen_string_literal: true

require "rails_helper"

class Party < ActiveRecord::Base
  belongs_to :location
end

CustomParty = Class.new

module Namespace1
  module Namespace2
    class Party
    end
  end
end

module Namespace
  class Party
  end
end

module PartyEngine
  module Namespace
    class Party
    end
  end
end

module Alchemy
  describe Resource do
    # Alchemy's standard module definition. Only engine_name is relevant here
    let(:module_definition) do
      {
        "name" => "party_list",
        "engine_name" => "party_engine",
        "navigation" => {
          "name" => "modules.party_list",
          "controller" => "/admin/parties",
          "action" => "index",
          "image" => "/assets/party_list_module.png"
        }
      }
    end

    let(:columns) do
      [
        double(:column, {name: "name", type: :string, array: false}),
        double(:column, {name: "hidden_value", type: :string, array: false}),
        double(:column, {name: "description", type: :text, array: false}),
        double(:column, {name: "id", type: :integer, array: false}),
        double(:column, {name: "starts_at", type: :datetime, array: false}),
        double(:column, {name: "location_id", type: :integer, array: false}),
        double(:column, {name: "organizer_id", type: :integer, array: false})
      ]
    end

    let(:resource) { Resource.new("admin/parties", module_definition) }

    before :each do
      # stubbing an ActiveRecord::ModelSchema...
      allow(Party).to receive(:columns).and_return columns
    end

    describe "#initialize" do
      context "when initialized with a module definition" do
        it "sets an instance variable that holds the module definition" do
          expect(resource.instance_variable_get(:@module_definition)).to eq(module_definition)
        end
      end
    end

    it "has a controller path accessor" do
      resource = Resource.new("admin/parties")
      expect(resource.controller_path).to eq("admin/parties")
    end

    describe "#model" do
      it "returns the @model instance variable" do
        expect(resource.model).to eq(Party)
      end

      context "when initialized with a custom model" do
        it "sets @model to custom model" do
          resource = Resource.new("admin/parties", nil, CustomParty)
          expect(resource.model).to eq(CustomParty)
        end
      end
    end

    describe "#namespaced_resource_name" do
      it "returns resource_name symbol with namespace (namespace_party for Namespace::Party), i.e. for use in forms" do
        namespaced_resource = Resource.new("admin/namespace/parties")
        expect(namespaced_resource.namespaced_resource_name).to eq(:namespace_party)
      end

      it "equals resource_name symbol if resource not namespaced" do
        namespaced_resource = Resource.new("admin/parties")
        expect(namespaced_resource.namespaced_resource_name).to eq(:party)
      end

      it "doesn't include the engine's name" do
        namespaced_resource = Resource.new("admin/party_engine/namespace/parties", module_definition)
        expect(namespaced_resource.namespaced_resource_name).to eq(:namespace_party)
      end
    end

    describe "#engine_name" do
      it "should return the engine name of the module" do
        resource = Resource.new("admin/party_engine/namespace/parties", module_definition)
        expect(resource.engine_name).to eq("party_engine")
      end
    end

    describe "#namespace_for_scope" do
      it "returns a scope for use in url_for based path helpers" do
        expect(resource.namespace_for_scope).to eq(%i[admin])
      end
    end

    describe "#attributes" do
      subject { resource.attributes }

      it "parses and returns the resource model's attributes from ActiveRecord::ModelSchema" do
        expect(subject).to eq([
          {name: "name", type: :string},
          {name: "hidden_value", type: :string},
          {name: "description", type: :text},
          {name: "starts_at", type: :datetime},
          {name: "location_id", type: :integer},
          {name: "organizer_id", type: :integer}
        ])
      end

      it "skips the standard database attributes (rails defaults)" do
        expect(subject.map { |el| el[:name] }).not_to include(%w[id updated_at created_at creator_id updater_id])
      end

      it "skips attributes returned by skipped_alchemy_resource_attributes" do
        allow(Party).to receive(:skipped_alchemy_resource_attributes) { %w[hidden_value] }
        expect(subject).to include({name: "id", type: :integer})
        expect(subject).not_to include({name: "hidden_value", type: :string})
      end

      context "when resource_relations are not defined" do
        it "includes the attribute" do
          expect(subject.detect { |a| a[:name] == "location_id" }).to eq({name: "location_id", type: :integer})
        end
      end

      context "with restricted attributes set" do
        before do
          allow(Party).to receive(:restricted_alchemy_resource_attributes) do
            [{name: "name", type: :string}]
          end
        end

        it "should include the restricted attributes" do
          expect(subject).to include(name: "name", type: :string)
        end
      end
    end

    context "when `skipped_alchemy_resource_attributes` is defined as class method in the model" do
      let(:custom_skipped_attributes) { %w[hidden_name] }

      before do
        allow(Party).to receive(:skipped_alchemy_resource_attributes) do
          custom_skipped_attributes
        end
      end

      describe "#attributes" do
        it "does not return the attributes returned by that method" do
          expect(resource.attributes.detect { |a| a[:name] == "hidden_name" }).to be_nil
          expect(resource.attributes.detect { |a| a[:name] == "name" }).not_to be_nil
        end
      end
    end

    describe "#searchable_attribute_names" do
      subject { resource.searchable_attribute_names }

      it "returns all attribute names of type string and text" do
        is_expected.to eq(["description", "hidden_value", "name"])
      end

      context "when model provides custom defined searchable attribute names" do
        before do
          allow(Party).to receive(:searchable_alchemy_resource_attributes) do
            %w[date venue age]
          end
        end

        it "returns the custom defined attribute names from the model" do
          is_expected.to eq(["age", "date", "venue"])
        end
      end

      context "when model has a relation defined" do
        before do
          allow(Party).to receive(:alchemy_resource_relations) do
            {
              location: {attr_method: "name", attr_type: :string}
            }
          end
        end

        it "also includes the searchable attributes of the relation" do
          is_expected.to eq(["description", "hidden_value", "location_name", "name"])
        end
      end

      context "with an array attribute" do
        let(:columns) do
          [
            double(:column, {name: "name", type: :string, array: false}),
            double(:column, {name: "languages", type: :string, array: true})
          ]
        end

        it "does not include this column" do
          is_expected.to eq(["name"])
        end
      end
    end

    describe "#search_field_name" do
      subject { resource.search_field_name }

      it "returns a ransack compatible search query" do
        is_expected.to eq("description_or_hidden_value_or_name_i_cont")
      end
    end

    describe "#editable_attributes" do
      subject { resource.editable_attributes }

      let(:columns) do
        [
          double(:column, {name: "name", type: :string}),
          double(:column, {name: "title", type: :string}),
          double(:column, {name: "synced_at", type: :datetime}),
          double(:column, {name: "remote_record_id", type: :string})
        ]
      end

      before do
        allow(Party).to receive(:restricted_alchemy_resource_attributes) do
          [:synced_at, :remote_record_id]
        end
      end

      it "does not contain restricted attributes" do
        is_expected.to eq([{name: "name", type: :string}, {name: "title", type: :string}])
      end

      context "with timestamps" do
        let(:columns) do
          [
            double(:column, {name: "name", type: :string}),
            double(:column, {name: "created_at", type: :datetime}),
            double(:column, {name: "updated_at", type: :datetime})
          ]
        end

        it "does not contain timestamps" do
          allow(Party).to receive(:skipped_alchemy_resource_attributes) { [] }
          expect(subject.pluck(:name)).to eq(["name"])
        end

        it "contains timestamps listed in a form group" do
          allow(Party).to receive(:alchemy_resource_form_groups) { {details: [:updated_at]} }
          expect(subject.pluck(:name)).to eq(["name", "updated_at"])
        end

        it "does not contain a grouped timestamp that is restricted" do
          allow(Party).to receive(:alchemy_resource_form_groups) { {details: ["updated_at"]} }
          allow(Party).to receive(:restricted_alchemy_resource_attributes) { [:updated_at] }
          expect(subject.pluck(:name)).to eq(["name"])
        end
      end
    end

    describe "#form_groups" do
      subject(:form_groups) do
        resource.form_groups.map { |group| [group[:heading], group[:attributes].pluck(:name)] }
      end

      let(:columns) do
        [
          double(:column, {name: "published", type: :boolean}),
          double(:column, {name: "until", type: :date}),
          double(:column, {name: "from", type: :date}),
          double(:column, {name: "lunch_ends_at", type: :time}),
          double(:column, {name: "lunch_starts_at", type: :time}),
          double(:column, {name: "seats", type: :integer}),
          double(:column, {name: "price", type: :decimal}),
          double(:column, {name: "location_id", type: :integer}),
          double(:column, {name: "kind", type: :integer}),
          double(:column, {name: "notes", type: :text}),
          double(:column, {name: "data", type: :json}),
          double(:column, {name: "subtitle", type: :string}),
          double(:column, {name: "title", type: :string}),
          double(:column, {name: "name", type: :string})
        ]
      end

      let(:default_order) do
        %w[
          name title subtitle data notes kind location_id price seats
          from until lunch_starts_at lunch_ends_at published
        ]
      end

      before do
        allow(Party).to receive(:defined_enums) { {"kind" => {"public" => 0}} }
        allow(Party).to receive(:alchemy_resource_relations) do
          {location: {attr_method: "name", attr_type: :string}}
        end
      end

      it "returns one group without heading in the default order" do
        is_expected.to eq([[nil, default_order]])
      end

      [
        %w[public_on public_until],
        %w[published_at published_until],
        %w[date end_date],
        %w[start_date end_date],
        %w[valid_from valid_to]
      ].each do |range_start, range_end|
        context "with #{range_start} and #{range_end}" do
          let(:columns) do
            [
              double(:column, {name: range_end, type: :date}),
              double(:column, {name: range_start, type: :date})
            ]
          end

          it "returns the start before the end" do
            is_expected.to eq([[nil, [range_start, range_end]]])
          end
        end
      end

      context "with a column of unknown type" do
        let(:columns) do
          [
            double(:column, {name: "area", type: nil}),
            double(:column, {name: "name", type: :string})
          ]
        end

        it "returns it like a text" do
          is_expected.to eq([[nil, %w[name area]]])
        end
      end

      context "when the model defines form groups" do
        before do
          allow(Party).to receive(:alchemy_resource_form_groups) { groups }
        end

        context "that are empty" do
          let(:groups) { {} }

          it "returns one group without heading" do
            is_expected.to eq([[nil, default_order]])
          end
        end

        context "with some of the fields" do
          let(:groups) { {opening_hours: %w[until from], details: %i[title name]} }

          it "keeps the given order and returns all other fields in a last group" do
            is_expected.to eq([
              ["Opening hours", %w[until from]],
              ["Party details", %w[title name]],
              ["Other", default_order - %w[until from title name]]
            ])
          end
        end

        context "with all fields" do
          let(:groups) { {details: default_order} }

          it "has no group for other fields" do
            is_expected.to eq([["Party details", default_order]])
          end
        end

        context "with a field in two groups" do
          let(:groups) { {details: %w[name], more: %w[name title]} }

          it "shows it in the first group only" do
            expect(form_groups.first(2)).to eq([["Party details", %w[name]], ["More", %w[title]]])
          end
        end

        context "with unknown fields" do
          let(:groups) { {details: %w[name location], more: %w[secret]} }

          it "ignores them and leaves out groups without fields" do
            is_expected.to eq([
              ["Party details", %w[name]],
              ["Other", default_order - %w[name]]
            ])
          end
        end

        context "with no known field" do
          let(:groups) { {details: %w[secret]} }

          it "returns one group without heading" do
            is_expected.to eq([[nil, default_order]])
          end
        end

        context "with a group named other" do
          let(:groups) { {other: %w[seats], details: %w[name]} }

          it "adds all other fields to it" do
            is_expected.to eq([
              ["Other", ["seats", *(default_order - %w[seats name])]],
              ["Party details", %w[name]]
            ])
          end
        end

        context "with a field that is not editable" do
          let(:groups) { {details: %w[name price]} }

          it "hides restricted fields" do
            allow(Party).to receive(:restricted_alchemy_resource_attributes) { %w[price] }
            expect(form_groups.flat_map(&:last)).to match_array(default_order - %w[price])
          end

          it "hides skipped fields" do
            allow(Party).to receive(:skipped_alchemy_resource_attributes) { %w[price] }
            expect(form_groups.flat_map(&:last)).to match_array(default_order - %w[price])
          end
        end
      end
    end

    describe "#form_groups of a taggable model" do
      subject do
        Resource.new("admin/locations").form_groups.map do |group|
          [group[:heading], group[:attributes].pluck(:name)]
        end
      end

      it "returns the tags last" do
        is_expected.to eq([[nil, %w[name tag_list]]])
      end

      it "returns the tags with the other fields" do
        allow(Location).to receive(:alchemy_resource_form_groups) { {details: %w[name]} }
        is_expected.to eq([["Details", %w[name]], ["Other", %w[tag_list]]])
      end

      it "returns the tags in the group that lists them" do
        allow(Location).to receive(:alchemy_resource_form_groups) { {details: %w[tag_list name]} }
        is_expected.to eq([["Details", %w[tag_list name]]])
      end
    end

    describe "#form_rows" do
      subject { resource.form_rows(attributes).map { |row| row.pluck(:name) } }

      context "with the start and end of a date range next to each other" do
        let(:attributes) do
          [
            {name: "starts_at", type: :datetime},
            {name: "ends_at", type: :datetime},
            {name: "lunch_starts_at", type: :time},
            {name: "lunch_ends_at", type: :time},
            {name: "public_on", type: :date},
            {name: "public_until", type: :date}
          ]
        end

        it "returns each range as one row" do
          is_expected.to eq([
            %w[starts_at ends_at],
            %w[lunch_starts_at lunch_ends_at],
            %w[public_on public_until]
          ])
        end
      end

      context "with attributes that are no date range" do
        let(:attributes) do
          [
            {name: "ends_at", type: :datetime},
            {name: "starts_at", type: :datetime},
            {name: "lunch_ends_at", type: :time},
            {name: "lunch", type: :string},
            {name: "lunch_until", type: :time},
            {name: "birthday", type: :date},
            {name: "starts_from", type: :string},
            {name: "until", type: :string}
          ]
        end

        it "returns each attribute as its own row" do
          is_expected.to eq(attributes.map { [_1[:name]] })
        end
      end
    end

    describe "#permitted_attributes" do
      subject { resource.permitted_attributes }

      let(:columns) do
        [
          double(:column, {name: "name", type: :string})
        ]
      end

      it "contains permitted attribute names" do
        is_expected.to eq(["name"])
      end

      context "with an updated_at column" do
        let(:columns) do
          [
            double(:column, {name: "name", type: :string}),
            double(:column, {name: "updated_at", type: :datetime})
          ]
        end

        it "does not contain updated_at" do
          is_expected.to eq(["name"])
        end
      end

      context "when model is taggable" do
        before do
          allow(Party).to receive(:<).with(Alchemy::Taggable) { true }
        end

        it "contains tag_list attribute" do
          is_expected.to match_array(["name", "tag_list"])
        end
      end
    end

    describe "#sorted_attributes" do
      subject { resource.sorted_attributes }

      let(:random_attrs) do
        Array.new(20) do
          double(:column, {name: "some_title", type: :string})
        end
      end

      let(:columns) do
        random_attrs + [
          double(:column, {name: "name", type: :string}),
          double(:column, {name: "updated_at", type: :datetime}),
          double(:column, {name: "public", type: :boolean})
        ]
      end

      it "sorts by name, booleans and updated_at" do
        expect(subject.uniq!).to eq([
          {name: "name", type: :string},
          {name: "some_title", type: :string},
          {name: "public", type: :boolean},
          {name: "updated_at", type: :datetime}
        ])
      end

      it "does not change the order of attributes" do
        expect { resource.sorted_attributes }.to_not change { resource.attributes.pluck(:name) }
      end
    end

    context "when alchemy_resource_relations defined as class method in the model" do
      let(:resource) { Resource.new("admin/events") }

      before do
        allow(Event).to receive(:alchemy_resource_relations) do
          {
            location: {attr_method: "name", attr_type: :string}
          }
        end
      end

      context ", but not an ActiveRecord association" do
        before do
          allow(Event).to receive(:respond_to?) do |arg|
            case arg
            when :reflect_on_all_associations
              false
            when :alchemy_resource_relations
              true
            end
          end
        end

        it "should raise error." do
          expect { resource.resource_relations }.to raise_error(MissingActiveRecordAssociation)
        end
      end

      describe "#resource_relations" do
        it "should contain model_association from ActiveRecord::Reflections" do
          relation = resource.resource_relations[:location_id]
          expect(relation.keys).to include(:model_association)
          expect(relation[:model_association].class).to be(ActiveRecord::Reflection::BelongsToReflection)
        end

        it "adds '_id' to relation key" do
          expect(resource.resource_relations[:location_id]).not_to be_nil
        end

        it "stores the relation name" do
          relation = resource.resource_relations[:location_id]
          expect(relation.keys).to include(:name)
          expect(relation[:name]).to eq("location")
        end

        it "stores an ActiveRecord::Relation scope for all records in a collection key" do
          expect(Location).to receive(:all).and_call_original
          expect(resource.resource_relations[:location_id][:collection]).to be_a(ActiveRecord::Relation)
        end

        context "when collection gets passed with a specific ActiveRecord::Relation" do
          before do
            allow(Event).to receive(:alchemy_resource_relations) do
              {
                location: {attr_method: "name", attr_type: :string, collection: Location.where(name: "foo")}
              }
            end
          end

          it "stores the given ActiveRecord::Relation scope in a collection key" do
            expect(resource.resource_relations[:location_id][:collection].where_values_hash).to eq({"name" => "foo"})
            expect(resource.resource_relations[:location_id][:collection]).to be_a(ActiveRecord::Relation)
          end
        end
      end

      describe "#model_associations" do
        it "skip default alchemy model associations" do
          expect(resource.model_associations.collect(&:name)).not_to include(*resource.class.const_get(:DEFAULT_SKIPPED_ASSOCIATIONS).map(&:to_sym))
        end
      end

      describe "#model_association_names" do
        it "returns an array of association names" do
          expect(resource.model_association_names).to include(:location)
        end
      end

      describe "#attributes" do
        it "contains the attribute of the related model" do
          expect(resource.attributes.detect { |a| a[:name] == "location_id" }.keys).to include(:relation)
        end

        it "contains the related model's column type as type" do
          expect(resource.attributes.detect { |a| a[:name] == "location_id" }[:type]).to eq(:string)
        end
      end
    end

    describe "#engine_name" do
      it "should return the engine name of the module" do
        expect(resource.engine_name).to eq("party_engine")
      end
    end

    describe "#in_engine?" do
      it "should return true if the module is shipped within an engine" do
        expect(resource.in_engine?).to eq(true)
      end
    end

    describe "#help_text_for" do
      it "should return a text as string for an attribute" do
        expect(resource.help_text_for(name: :name)).to eq("Party")
      end
      it "should return nil for a nonexistent attribute" do
        expect(resource.help_text_for(name: :nonexistent_attribute_dummy)).to be_nil
      end
    end
  end
end
