module Foobara
  module Manifest
    class Type < BaseManifest
      self.category_symbol = :type

      class << self
        def new(root_manifest, path)
          # TODO: can remove this simplecov:disable when persistence is finally not loaded in the test suite
          # simplecov:disable
          type = super

          if self == Type && type.model?
            Model.new(type.root_manifest, type.manifest_path)
          else
            type
          end
          # simplecov:enable
        end
      end

      def type_manifest
        relevant_manifest
      end

      def model?
        !builtin? && extends_symbol?(:model)
      end

      def array?
        !builtin? && extends_symbol?(:array)
      end

      def attributes?
        !builtin? && extends_symbol?(:attributes)
      end

      def associative_array?
        !builtin? && extends_symbol?(:associative_array)
      end

      def tuple?
        !builtin? && extends_symbol?(:tuple)
      end

      def base_type
        base_type_symbol = self[:base_type]

        if base_type_symbol
          Type.new(root_manifest, [:type, self[:base_type]])
        end
      end

      def target_class
        if target_classes.size != 1
          # simplecov:disable
          raise "Can only use #target_class for types with one target class but #{name} has #{target_classes.size}"
          # simplecov:enable
        end

        target_classes[0]
      end

      def types_depended_on
        @types_depended_on ||= self[:types_depended_on].map do |type_reference|
          Type.new(root_manifest, [:type, type_reference])
        end
      end

      def type_name
        scoped_name
      end

      def type_symbol
        scoped_full_name.to_sym
      end

      def full_type_name
        scoped_full_name
      end

      # TODO: replace this with primitive?
      def builtin?
        BuiltinTypes.builtin_reference?(reference) || self[:builtin]
      end

      def primitive?
        declaration_data.is_a?(::String) || declaration_data.is_a?(::Symbol)
      end

      # This name is confusing.
      # This represents a type that is 1) registered 2) not primitive 3) does not inherit from :model
      # Because this is a Manifest::Type it is registered by definition. Non-registered types are
      # represented in the manifest only as type declarations scattered the other categories where
      # needed.
      def custom?
        !primitive? && !extends_symbol?(:model)
      end

      def extends_symbol?(symbol)
        type = base_type

        while type
          return true if type.reference.to_sym == symbol

          type = type.base_type
        end

        false
      end

      def to_type_declaration_from_declaration_data
        TypeDeclaration.new(root_manifest, [*manifest_path, :declaration_data])
      end
    end
  end
end
