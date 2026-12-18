# frozen_string_literal: true

module Alchemy
  class Tidy
    # Until Alchemy 6 trashing an element removed its position and unpublished it.
    # Elements that lost their position but have a publication date are not trash.
    class ElementsWithoutPosition
      class << self
        def trashed
          all.draft
        end

        def published
          all.scheduled
        end

        private

        def all
          Alchemy::Element.unscoped.where(position: nil)
        end
      end
    end
  end
end
