module Foobara
  module Manifest
    class TypeDeclaration < BaseManifest
      def detached_entity?
        return @detached_entity if defined?(@detached_entity)

        @detached_entity = to_type.detached_entity?
      end

      def to_detached_entity
        raise "not an detached_entity" unless detached_entity?

        if to_type.primitive?
          # simplecov:disable
          raise "detached_entity extension instead of an detached_entity"
          # simplecov:enable
        end

        type = to_type

        raise "not an detached_entity" unless type.detached_entity?

        type
      end

      def entity?
        return @entity if defined?(@entity)

        @entity = to_type.entity?
      end

      def to_entity
        raise "not an entity" unless entity?

        if to_type.primitive?
          # simplecov:disable
          raise "entity extension instead of an entity"
          # simplecov:enable
        end

        type = to_type

        raise "not an entity" unless type.entity?

        type
      end
    end
  end
end
