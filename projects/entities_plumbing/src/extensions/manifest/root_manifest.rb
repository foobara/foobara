module Foobara
  module Manifest
    class RootManifest < BaseManifest
      def detached_entities
        organizations.map(&:detached_entities).flatten
      end

      def entities
        organizations.map(&:entities).flatten
      end

      def detached_entity_by_name(name)
        type = type_by_name(name)

        raise "#{name} is not a detached entity" unless type.detached_entity?

        type
      end

      def entity_by_name(name)
        type = type_by_name(name)

        raise "#{name} is not an entity" unless type.entity?

        type
      end
    end
  end
end
