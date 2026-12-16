# frozen_string_literal: true

require "active_support"
require "active_support/core_ext"
require "active_support/inflector"

module Alchemy
  # = Alchemy::Resource
  #
  # Used to DRY up resource like structures in Alchemy's admin backend.
  # So far Language, User and Tag already uses this.
  #
  # It provides convenience methods to create an admin interface without further knowledge about
  # the model and the controller (it's instantiated with controller_path at least and guesses the model accordingly)
  #
  # For examples how to use in controllers see Alchemy::ResourcesController or inherit from it directly.
  #
  # == Naming Conventions
  #
  # As Rails' form helpers, path helpers, etc. and declarative authorization rely on controller_path even if the model
  # class is named differently (or sits in another namespace) model and controller are handled separatly here.
  # Therefore "resource" always refers to the controller_path whereas "model" refers to the model class.
  #
  # == Skip attributes
  #
  # Usually you don't want your users to see and edit all attributes provided by a model. Hence some default attributes,
  # namely id, created_at and creator_id are not returned by Resource#attributes.
  #
  # The updated_at attribute is visible in the index view, but not editable unless a form group lists it.
  #
  # If you want to skip a different set of attributes just define a +skipped_alchemy_resource_attributes+ class method in your model class
  # that returns an array of strings.
  #
  # === Example
  #
  #     def self.skipped_alchemy_resource_attributes
  #       %w(id updated_at secret_token remote_ip)
  #     end
  #
  # == Restrict attributes
  #
  # Beside skipping certain attributes you can also restrict them. Restricted attributes can not be edited by the user but still be seen in the index view.
  # No attributes are restricted by default.
  #
  # === Example
  #
  #     def self.restricted_alchemy_resource_attributes
  #       %w(synced_at remote_record_id)
  #     end
  #
  # == Group form fields
  #
  # The form shows all editable attributes in a default order: name and title, texts, selects, numbers, dates, booleans and tags.
  # Define a +alchemy_resource_form_groups+ class method to group them under headings. Attributes and groups are shown
  # in the given order. All other attributes and the tags (+tag_list+) are shown in a last group named +other+.
  #
  # === Example
  #
  #     def self.alchemy_resource_form_groups
  #       {
  #         details: %w[name description event_type location_id],
  #         schedule: %w[starts_at ends_at lunch_starts_at lunch_ends_at]
  #       }
  #     end
  #
  # The headings are translated in the +alchemy.resource_form_groups.<resource_name>+ scope.
  #
  # == Searchable attributes
  #
  # By default all :text and :string based attributes are searchable in the admin interface.
  # You can overwrite this behaviour by providing a set of attribute names that should be searchable instead.
  #
  # === Example
  #
  #    def self.searchable_alchemy_resource_attributes
  #      %w(remote_record_id firstname lastname age)
  #    end
  #
  # == Resource relations
  #
  # Alchemy::Resource can take care of ActiveRecord relations.
  #
  # === BelongsTo Relations
  #
  # For belongs_to associations you will have to define a +alchemy_resource_relations+ class method in your model class:
  #
  #     def self.alchemy_resource_relations
  #       {
  #         location: {attr_method: 'name', attr_type: 'string'},
  #         organizer: {attr_method: 'name', attr_type: 'string'}
  #       }
  #     end
  #
  # With this knowledge Resource#attributes will return location#name and organizer#name instead of location_id
  # and organizer_id. Refer to Alchemy::ResourcesController for further details on usage.
  #
  # == Creation
  #
  # Resource needs a controller_path at least. Without other arguments it will guess the model name from it and assume
  # that the model doesn't live in an engine. Moreover model and controller has to follow Rails' naming convention:
  #
  #   Event -> EventsController
  #
  # It will also strip "admin" automatically, so this is also valid:
  #
  #   Event -> Admin::EventsController
  #
  # If your Resource and it's controllers are part of an engine you need to provide Alchemy's module_definition,
  # so resource can provide the correct url_proxy. If you don't declare it in Alchemy, you need at least provide the
  # following hash (i.e. if your engine is named EventEngine):
  #
  #     resource = Resource.new(controller_path, {"engine_name" => "event_engine"})
  #
  # If you don't want to stick with these conventions you can separate model and controller by providing
  # a model class (for example used by Alchemy's Tags admin interface):
  #
  #     resource = Resource.new('/admin/tags', {"engine_name"=>"alchemy"}, Gutentag::Tag)
  #
  class Resource
    include Alchemy::Admin::ResourceName

    attr_accessor :resource_relations, :model_associations
    attr_reader :model, :controller_path

    DEFAULT_SKIPPED_ATTRIBUTES = %w[id created_at creator_id]
    DEFAULT_SKIPPED_ASSOCIATIONS = %w[creator]
    TIMESTAMP_ATTRIBUTES = %w[created_at updated_at]
    FORM_ORDER_BY_TYPE = {
      string: 2,
      integer: 5,
      bigint: 5,
      decimal: 5,
      float: 5,
      date: 6,
      datetime: 6,
      time: 6,
      boolean: 7,
      tags: 8
    }.freeze
    RANGE_START_WORDS = %w[start starts begin begins from on at]
    RANGE_END_WORDS = %w[end ends until to]
    SEARCHABLE_COLUMN_TYPES = [:string, :text]

    def initialize(controller_path, module_definition = nil, custom_model = nil)
      @controller_path = controller_path
      @module_definition = module_definition
      @model = custom_model || guess_model_from_controller_path
      if model.respond_to?(:alchemy_resource_relations)
        if !model.respond_to?(:reflect_on_all_associations)
          raise MissingActiveRecordAssociation
        end

        store_model_associations
        map_relations
      end
    end

    def namespaced_resource_name
      @_namespaced_resource_name ||= begin
        namespaced_resources_name.to_s.singularize
      end.to_sym # Rails >= 6.0.3.7 needs symbols in polymorphic routes
    end

    def namespaced_resources_name
      @_namespaced_resources_name ||= begin
        resource_name_array = resource_array.dup
        resource_name_array.delete(engine_name) if in_engine?
        resource_name_array.join("_")
      end.to_sym # Rails >= 6.0.3.7 needs symbols in polymorphic routes
    end

    def namespace_for_scope
      namespace_array = namespace_diff
      namespace_array.delete(engine_name) if in_engine?
      namespace_array.map(&:to_sym) # Rails >= 6.0.3.7 needs symbols in polymorphic routes
    end

    # Returns an array of underscored association names
    #
    def model_association_names
      return unless model_associations

      model_associations.map do |assoc|
        assoc.name.to_sym
      end
    end

    def attributes
      @_attributes ||= model.columns.filter_map do |col|
        next if skipped_attributes.include?(col.name)

        {
          name: col.name,
          type: resource_column_type(col),
          relation: resource_relation(col.name),
          enum: enum_values_collection_for_select(col.name)
        }.delete_if { |_k, v| v.blank? }
      end
    end

    def enum_values_collection_for_select(column_name)
      enum = model.defined_enums[column_name]
      return if enum.blank?

      enum.keys.map do |key|
        [
          ::I18n.t(key, scope: [
            :activerecord, :attributes, model.model_name.i18n_key, "#{column_name}_values"
          ], default: key.humanize),
          key
        ]
      end
    end

    # Returns a sorted array of attributes.
    #
    # Attribute called "name" comes first.
    # Attribute called "updated_at" comes last.
    # Boolean type attributes come after non-boolean attributes but before "updated_at".
    #
    def sorted_attributes
      @_sorted_attributes ||= attributes.sort_by do |attr|
        [
          (attr[:name] == "name") ? 0 : 1,
          (attr[:name] == "updated_at") ? 3 : 2,
          (attr[:type] == :boolean) ? 2 : 1,
          attr[:name]
        ]
      end
    end

    # Returns all attributes that are neither restricted nor timestamps.
    #
    # Timestamps are only editable if the model lists them in +alchemy_resource_form_groups+.
    #
    def editable_attributes
      not_editable = restricted_attributes.map(&:to_s) +
        (TIMESTAMP_ATTRIBUTES - form_group_definitions.values.flatten)
      attributes.reject { |h| not_editable.include?(h[:name].to_s) }
    end

    # Returns the editable attributes and the tags in the order and groups the form shows them.
    #
    # Without +alchemy_resource_form_groups+ this is one group without a heading. Otherwise all attributes
    # that are in no group are in a group named +other+, which comes last unless the model defines it.
    #
    # @return [Array<Hash{Symbol => String, nil, Array<Hash>}>] Hashes with a +:heading+ and the +:attributes+
    def form_groups
      remaining = form_attributes.sort_by { |attribute| form_sort_key(attribute) }

      groups = form_group_definitions.transform_values do |names|
        grouped = names.filter_map { |name| remaining.find { _1[:name] == name } }.uniq
        remaining -= grouped
        grouped
      end.compact_blank

      return [{heading: nil, attributes: remaining}] if groups.empty?

      groups["other"] = [*groups["other"], *remaining] if remaining.any?
      groups.map { |group, attributes| {heading: form_group_heading(group), attributes:} }
    end

    # Puts the start and the end of a date range into one row, if they are next to each other.
    #
    # @param attributes [Array<Hash>] The +:attributes+ of one of the {form_groups}
    # @return [Array<Array<Hash>>]
    def form_rows(attributes)
      attributes.slice_when { |first, second| !date_range?(first, second) }.to_a
    end

    # Returns a list of attribute names that are permitted to be updated.
    # Uses {editable_attributes} and adds {tag_list} if model is taggable.
    # Used in strong parameters of Alchemy::Admin::ResourcesController.
    #
    # @return [Array<String>]
    def permitted_attributes
      attrs = editable_attributes.map { _1[:name] }
      if model < Alchemy::Taggable
        attrs << "tag_list"
      end
      attrs
    end

    # Returns all attribute names that are searchable in the admin interface
    #
    def searchable_attribute_names
      if model.respond_to?(:searchable_alchemy_resource_attributes)
        model.searchable_alchemy_resource_attributes
      else
        attributes.select { |a| searchable_attribute?(a) }
          .concat(searchable_relation_attributes(attributes))
          .collect { |h| h[:name] }
      end.sort
    end

    # Search field input name
    #
    # Joins all searchable attribute names into a Ransack compatible search query
    #
    def search_field_name
      searchable_attribute_names.join("_or_") + "_i_cont"
    end

    def in_engine?
      !engine_name.nil?
    end

    def engine_name
      @module_definition && @module_definition["engine_name"]
    end

    # Returns a help text for resource's form or nil if no help text is available
    #
    # === Example:
    #
    #   de:
    #     alchemy:
    #       resource_help_texts:
    #         my_resource_name:
    #           attribute_name: This is the fancy help text
    #
    def help_text_for(attribute)
      ::I18n.translate!(attribute[:name], scope: [:alchemy, :resource_help_texts, resource_name])
    rescue ::I18n::MissingTranslationData
      nil
    end

    # Return attributes that should be viewable but not editable.
    #
    def restricted_attributes
      if model.respond_to?(:restricted_alchemy_resource_attributes)
        model.restricted_alchemy_resource_attributes
      else
        []
      end
    end

    # Return attributes that should neither be viewable nor editable.
    #
    def skipped_attributes
      if model.respond_to?(:skipped_alchemy_resource_attributes)
        model.skipped_alchemy_resource_attributes
      else
        DEFAULT_SKIPPED_ATTRIBUTES
      end
    end

    private

    def form_group_definitions
      return {} unless model.respond_to?(:alchemy_resource_form_groups)

      model.alchemy_resource_form_groups.to_h do |group, names|
        [group.to_s, names.map(&:to_s)]
      end
    end

    def form_attributes
      return editable_attributes unless model.method_defined?(:tag_list)

      editable_attributes + [{name: "tag_list", type: :tags}]
    end

    def form_group_heading(group)
      default = (group == "other") ? Alchemy.t(:other, scope: "resources.form_groups") : group.humanize
      ::I18n.t(group, scope: [:alchemy, :resource_form_groups, resource_name], default:)
    end

    def form_sort_key(attribute)
      [form_sort_position(attribute), *form_sort_name(attribute)]
    end

    def form_sort_position(attribute)
      return 0 if attribute[:name] == "name"
      return 1 if attribute[:name] == "title"
      return 4 if attribute[:relation] || attribute[:enum]

      FORM_ORDER_BY_TYPE.fetch(attribute[:type]&.to_sym, 3)
    end

    # Sorts the end of a date range right after its start.
    def form_sort_name(attribute)
      name = attribute[:name]
      return [name, 0, name] unless date_attribute?(attribute)

      words = name.split("_")
      range_name = (words - RANGE_START_WORDS - RANGE_END_WORDS).join("_")
      [range_name, words.intersect?(RANGE_END_WORDS) ? 1 : 0, name]
    end

    def date_range?(first, second)
      return false unless date_attribute?(first) && date_attribute?(second)

      range_name, position = form_sort_name(first)
      position == 0 && form_sort_name(second).first(2) == [range_name, 1]
    end

    def date_attribute?(attribute)
      !attribute[:relation] && %i[date datetime time].include?(attribute[:type]&.to_sym)
    end

    def searchable_attribute?(attribute)
      SEARCHABLE_COLUMN_TYPES.include?(attribute[:type].to_sym) && !attribute.key?(:relation)
    end

    def searchable_attribute_on_relation?(attribute)
      attribute.key?(:relation) &&
        SEARCHABLE_COLUMN_TYPES.include?(attribute[:relation][:attr_type].to_sym)
    end

    def searchable_relation_attributes(attrs)
      attrs.select { |a| searchable_attribute_on_relation?(a) }.map { |a| searchable_relation_attribute(a) }
    end

    def searchable_relation_attribute(attribute)
      {
        name: "#{attribute[:relation][:model_association].name}_#{attribute[:relation][:attr_method]}",
        type: attribute[:relation][:attr_type]
      }
    end

    def guess_model_from_controller_path
      resource_model_name.classify.constantize
    end

    def namespace_diff
      controller_path_array - resource_array
    end

    def resource_relation_type(column_name)
      resource_relation(column_name).try(:[], :attr_type)
    end

    def resource_relation_class(association)
      class_name = association.options[:class_name] || association.name.to_s.classify
      class_name.constantize
    end

    def resource_column_type(col)
      resource_relation_type(col.name) || (col.try(:array) ? :array : col.type)
    end

    def resource_relation(column_name)
      resource_relations[column_name.to_sym] if resource_relations
    end

    # Expands the resource_relations hash with matching activerecord associations data.
    def map_relations
      self.resource_relations = {}
      model.alchemy_resource_relations.each do |name, options|
        relation_name = name.to_s.gsub(/_id$/, "") # ensure that we don't have an id
        association = association_from_relation_name(relation_name)
        foreign_key = association.options[:foreign_key] || :"#{association.name}_id"
        collection = options[:collection] || resource_relation_class(association).all
        resource_relations[foreign_key] = options.merge(
          model_association: association,
          name: relation_name,
          collection: collection
        )
      end
    end

    # Stores all activerecord associations in model_associations attribute
    def store_model_associations
      self.model_associations = model.reflect_on_all_associations.delete_if { |a| DEFAULT_SKIPPED_ASSOCIATIONS.include?(a.name.to_s) }
    end

    # Returns activerecord association that has the given name
    def association_from_relation_name(name)
      model_associations.detect { |a| a.name == name.to_sym }
    end
  end
end
