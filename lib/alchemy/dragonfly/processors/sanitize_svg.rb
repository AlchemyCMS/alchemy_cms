# frozen_string_literal: true

require "alchemy/svg_sanitizer"

module Alchemy
  module Dragonfly
    module Processors
      class SanitizeSvg
        def call(content)
          content.update(Alchemy::SvgSanitizer.call(content.data))
        end
      end
    end
  end
end
