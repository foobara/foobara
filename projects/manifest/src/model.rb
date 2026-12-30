require_relative "type"

module Foobara
  module Manifest
    class Model < Type
      self.category_symbol = :type

      optional_keys :delegates

      alias model_manifest relevant_manifest

      def attributes_type
        Attributes.new(root_manifest, [*manifest_path, :declaration_data, :attributes_declaration])
      end

      def guaranteed_to_exist?(attribute_name)
        return true if attributes_type.required?(attribute_name)

        guaranteed_to_exist = DataPath.value_at([:delegates, :guaranteed_to_exist], relevant_manifest)

        return false unless guaranteed_to_exist

        guaranteed_to_exist.include?(attribute_name.to_sym) || guaranteed_to_exist.include?(attribute_name.to_s)
      end

      def attribute_names
        attributes_type.attribute_names
      end

      def full_model_name
        scoped_full_name
      end
    end
  end
end
