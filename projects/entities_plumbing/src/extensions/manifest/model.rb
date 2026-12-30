module Foobara
  module Manifest
    class Model < Type
      class << self
        def associations(type, path = DataPath.new, result = {}, initial: true)
          if type.detached_entity? && !initial
            type = type.to_type if type.is_a?(TypeDeclaration)
            result[path.to_s] = type
          elsif type.model?
            type = type.to_type if type.is_a?(TypeDeclaration)
            associations(type.attributes_type, path, result, initial: false)
          elsif type.tuple?
            type = type.to_type_declaration_from_declaration_data if type.is_a?(Type)
            type.element_types&.each&.with_index do |element_type, index|
              associations(element_type, path.append(index), result, initial: false)
            end
          elsif type.array?
            type = type.to_type_declaration_from_declaration_data if type.is_a?(Type)
            element_type = type.element_type

            if element_type
              associations(element_type, path.append(:"#"), result, initial: false)
            end
          elsif type.attributes?
            type = type.to_type_declaration_from_declaration_data if type.is_a?(Type)
            type.attribute_declarations.each_pair do |attribute_name, element_type|
              associations(element_type, path.append(attribute_name), result, initial: false)
            end
          # simplecov:disable
          elsif type.associative_array?
            if contains_associations?(type)
              raise "Associative array types with associations in them are not currently supported. " \
                    "Use attributes type if you can or set the key_type and/or value_type to duck type"
            end
          end
          # simplecov:enable

          result
        end
      end

      def has_associations?(type = attributes_type)
        case type
        when Entity
          true
        when Model
          has_associations?(type.attributes_type)
        when Attributes
          type.attribute_declarations.values.any? do |attribute_declaration|
            has_associations?(attribute_declaration)
          end
        when Array
          has_associations?(type.element_type)
        when TypeDeclaration
          has_associations?(type.to_type)
        when Type
          type.entity?
        else
          # simplecov:disable
          raise "not sure how to proceed with #{type}"
          # simplecov:enable
        end
      end
    end
  end
end
