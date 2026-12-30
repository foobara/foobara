module Foobara
  module Manifest
    class Organization < BaseManifest
      def detached_entities
        domains.map(&:detached_entities).flatten
      end

      def entities
        domains.map(&:entities).flatten
      end
    end
  end
end
