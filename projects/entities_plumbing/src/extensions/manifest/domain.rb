module Foobara
  module Manifest
    class Domain < BaseManifest
      def detached_entities
        @detached_entities ||= models.select(&:detached_entity?)
      end

      def entities
        @entities ||= detached_entities.select(&:entity?)
      end
    end
  end
end
