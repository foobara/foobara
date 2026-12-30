module Foobara
  module Manifest
    class Type < BaseManifest
      self.category_symbol = :type

      class << self
        def new(root_manifest, path)
          type = super

          if self == Type
            if type.entity?
              type = Entity.new(type.root_manifest, type.manifest_path)
            elsif type.detached_entity?
              type = DetachedEntity.new(type.root_manifest, type.manifest_path)
            elsif type.model?
              type = Model.new(type.root_manifest, type.manifest_path)
            end
          end

          type
        end
      end

      def entity?
        !builtin? && extends_symbol?(:entity)
      end

      def detached_entity?
        !builtin? && extends_symbol?(:detached_entity)
      end
    end
  end
end
