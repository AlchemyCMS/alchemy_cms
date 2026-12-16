# frozen_string_literal: true

module Alchemy
  # Sanitizes the value of a Richtext ingredient.
  #
  # Uses the +sanitizer+ settings of the ingredient if present.
  # Otherwise only the markup the ingredient's TinyMCE toolbar and plugins can produce is allowed.
  #
  # Subclass it and extend +BUTTONS+ or +PLUGINS+ to allow the markup of custom TinyMCE buttons or plugins
  # and set it as +Alchemy.config.richtext_sanitizer+.
  #
  class RichtextSanitizer
    BASE = {tags: %w[p br]}.freeze

    # TinyMCE format names and the markup they produce
    FORMATS = {
      "bold" => {tags: %w[strong]},
      "italic" => {tags: %w[em]},
      "underline" => {tags: %w[span], attributes: %w[style]},
      "strikethrough" => {tags: %w[s]},
      "subscript" => {tags: %w[sub]},
      "superscript" => {tags: %w[sup]},
      "code" => {tags: %w[code]},
      "alignleft" => {attributes: %w[style]},
      "aligncenter" => {attributes: %w[style]},
      "alignright" => {attributes: %w[style]},
      "alignjustify" => {attributes: %w[style]},
      **%w[h1 h2 h3 h4 h5 h6 p blockquote div pre].to_h { [_1, {tags: [_1]}] }
    }.freeze

    # TinyMCE toolbar buttons and the markup or formats they produce
    BUTTONS = {
      **%w[
        bold italic underline strikethrough subscript superscript
        h1 h2 h3 h4 h5 h6 blockquote
        alignleft aligncenter alignright alignjustify
      ].to_h { [_1, {formats: [_1]}] },
      "numlist" => {tags: %w[ol li]},
      "bullist" => {tags: %w[ul li]},
      "indent" => {attributes: %w[style]},
      "outdent" => {attributes: %w[style]},
      "hr" => {tags: %w[hr]},
      "link" => {tags: %w[a], attributes: %w[href class title target rel]},
      "alchemy_link" => {tags: %w[a], attributes: %w[href class title target rel]},
      "anchor" => {tags: %w[a], attributes: %w[id]},
      "ltr" => {attributes: %w[dir]},
      "rtl" => {attributes: %w[dir]},
      "forecolor" => {tags: %w[span], attributes: %w[style]},
      "backcolor" => {tags: %w[span], attributes: %w[style]},
      "fontsize" => {tags: %w[span], attributes: %w[style]},
      "fontfamily" => {tags: %w[span], attributes: %w[style]},
      "lineheight" => {attributes: %w[style]},
      "table" => {
        tags: %w[table caption colgroup col thead tbody tfoot tr th td],
        attributes: %w[border style colspan rowspan scope]
      },
      "blocks" => {block_formats: true},
      "styles" => {style_formats: true}
    }.freeze

    # TinyMCE plugins producing markup without a toolbar button (i.e. by keyboard shortcut)
    PLUGINS = BUTTONS.slice("link", "alchemy_link").freeze

    DEFAULT_BLOCK_FORMATS = "Paragraph=p;Heading 1=h1;Heading 2=h2;Heading 3=h3;" \
      "Heading 4=h4;Heading 5=h5;Heading 6=h6;Preformatted=pre"

    DEFAULT_STYLE_FORMATS = %w[
      h1 h2 h3 h4 h5 h6
      bold italic underline strikethrough superscript subscript code
      p blockquote div pre
      alignleft aligncenter alignright alignjustify
    ].map { {format: _1} }.freeze

    def self.derived_settings_cache
      @_derived_settings_cache ||= Concurrent::Map.new
    end

    def initialize(ingredient)
      @ingredient = ingredient
    end

    def settings
      explicit = @ingredient.sanitizer_settings
      return explicit.to_h.symbolize_keys if explicit.present?

      self.class.derived_settings_cache.compute_if_absent([tinymce_config, loaded_plugins]) { derived_settings }
    end

    def sanitize(html)
      Rails::HTML::Sanitizer.best_supported_vendor.safe_list_sanitizer.new.sanitize(html.to_s, **settings)
    end

    private

    def derived_settings
      tags = Set.new(BASE[:tags])
      attributes = Set.new

      markup = toolbar_buttons.flat_map { markup_for_button(_1) } +
        loaded_plugins.filter_map { self.class::PLUGINS[_1] }
      markup.each do |entry|
        tags.merge(entry.fetch(:tags, []))
        attributes.merge(entry.fetch(:attributes, []))
      end

      {tags: tags.sort.freeze, attributes: attributes.sort.freeze}.freeze
    end

    def tinymce_config
      @_tinymce_config ||= Alchemy::Tinymce.init.with_indifferent_access.merge(@ingredient.custom_tinymce_config)
    end

    def loaded_plugins
      plugins = @ingredient.custom_tinymce_config.fetch(:plugins, Alchemy::Tinymce.plugins)
      Array(plugins).join(" ").split(/[\s,]+/).reject(&:blank?)
    end

    def toolbar_buttons
      numbered_toolbars = (1..9).map { tinymce_config[:"toolbar#{_1}"] }.grep(String)
      toolbar = numbered_toolbars.presence || tinymce_config[:toolbar]
      return [] unless toolbar

      Array(toolbar).join(" ").split(/[\s|]+/).reject(&:blank?)
    end

    def markup_for_button(button)
      definition = self.class::BUTTONS[button]
      return [] unless definition

      if definition[:block_formats]
        block_format_markup
      elsif definition[:style_formats]
        style_format_markup(tinymce_config.fetch(:style_formats, DEFAULT_STYLE_FORMATS))
      else
        [definition, *Array(definition[:formats]).map { self.class::FORMATS.fetch(_1, {}) }]
      end
    end

    def block_format_markup
      tinymce_config.fetch(:block_formats, DEFAULT_BLOCK_FORMATS).split(";").filter_map do |entry|
        tag = entry.split("=").last&.strip
        {tags: [tag]} if tag.present?
      end
    end

    def style_format_markup(formats)
      Array(formats).flat_map do |format|
        format = format.to_h.with_indifferent_access
        next style_format_markup(format[:items]) if format[:items]
        next [self.class::FORMATS.fetch(format[:format], {})] if format[:format]

        markup = {tags: [format[:block], format[:inline]].compact, attributes: []}
        markup[:attributes] << "class" if format[:classes].present?
        markup[:attributes] << "style" if format[:styles].present?
        markup[:attributes].concat(format[:attributes].keys.map(&:to_s)) if format[:attributes].present?
        [markup]
      end
    end
  end
end
