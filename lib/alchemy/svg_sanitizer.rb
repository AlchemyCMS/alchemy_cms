# frozen_string_literal: true

require "alchemy/svg_scrubber"

module Alchemy
  module SvgSanitizer
    extend self

    # @param [String] unsafe_xml - The SVG markup
    # @return [String] - The SVG markup without dangerous elements and attributes
    def call(unsafe_xml)
      unsafe_xml = unsafe_xml.to_s.dup.force_encoding("UTF-8")
      scrubber = SvgScrubber.new
      if document?(unsafe_xml)
        ::Loofah.xml_document(unsafe_xml).scrub!(scrubber).to_s
      else
        ::Loofah.xml_fragment(unsafe_xml).scrub!(scrubber).to_s
      end
    end

    private

    def document?(unsafe)
      unsafe.include?("<?xml") || unsafe.include?("<!DOCTYPE")
    end
  end
end
