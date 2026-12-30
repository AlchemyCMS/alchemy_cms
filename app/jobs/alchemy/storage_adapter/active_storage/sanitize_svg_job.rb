# frozen_string_literal: true

require "alchemy/svg_sanitizer"

module Alchemy
  class StorageAdapter
    class ActiveStorage::SanitizeSvgJob < BaseJob
      # @param [Alchemy::Attachment, Alchemy::Picture] attachable
      # @param [Symbol] file_accessor - :file for Alchemy::Attachment, :image_file for Alchemy::Picture
      def perform(attachable, file_accessor: :image_file)
        return unless attachable.svg?

        blob = attachable.send(file_accessor).blob
        return if blob.metadata[:sanitized]

        sanitized = SvgSanitizer.call(blob.download)

        Tempfile.create([blob.filename.base, blob.filename.extension]) do |file|
          file.puts(sanitized)
          file.rewind
          blob.upload(file)
        end

        blob.metadata[:sanitized] = true
        blob.save!
      end
    end
  end
end
