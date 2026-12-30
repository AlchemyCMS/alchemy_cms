# frozen_string_literal: true

# Dragonfly is only needed for the legacy dragonfly storage adapter
# and needs to be added to the app's Gemfile.
if defined?(::Dragonfly)
  require "alchemy/dragonfly/processors/crop_resize"
  require "alchemy/dragonfly/processors/auto_orient"
  require "alchemy/dragonfly/processors/thumbnail"
  require "alchemy/dragonfly/processors/sanitize_svg"

  # Logger
  Dragonfly.logger = Rails.logger

  # Add model functionality
  if defined?(ActiveRecord::Base)
    ActiveRecord::Base.extend Dragonfly::Model
    ActiveRecord::Base.extend Dragonfly::Model::Validations
  end

  # Dragonfly 1.4.0 only allows `quality` as argument to `encode`
  Dragonfly::ImageMagick::Processors::Encode::WHITELISTED_ARGS << "flatten"
  Dragonfly::ImageMagick::Processors::Encode::WHITELISTED_ARGS << "background"

  Rails.application.config.after_initialize do
    Dragonfly.app(:alchemy_pictures).add_processor(:crop_resize, Alchemy::Dragonfly::Processors::CropResize.new)
    Dragonfly.app(:alchemy_pictures).add_processor(:auto_orient, Alchemy::Dragonfly::Processors::AutoOrient.new)
    Dragonfly.app(:alchemy_pictures).add_processor(:thumbnail, Alchemy::Dragonfly::Processors::Thumbnail.new)
    Dragonfly.app(:alchemy_pictures).add_processor(:sanitize_svg, Alchemy::Dragonfly::Processors::SanitizeSvg.new)
    Dragonfly.app(:alchemy_attachments).add_processor(:sanitize_svg, Alchemy::Dragonfly::Processors::SanitizeSvg.new)

    # An SVG opened as a top-level document executes its embedded scripts.
    Dragonfly.app(:alchemy_pictures).response_header("content-disposition") do |job, _request, headers|
      if job.mime_type == Alchemy::StorageAdapter::Dragonfly::SVG_MIME_TYPE
        ["attachment", headers["content-disposition"]].compact.join("; ")
      else
        headers["content-disposition"]
      end
    end
  end
end
