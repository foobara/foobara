module Foobara
  module BuiltinTypes
    module Model
      module Validators
        class ModelInstanceIsValid < TypeDeclarations::Processor
          class << self
            def requires_parent_declaration_data?
              true
            end

            def requires_declaration_data?
              false
            end
          end

          def expected_type_symbol = :model

          def applicable?(model_instance)
            model_instance && !model_instance.skip_validations
          end

          def process_value(model_instance)
            Outcome.new(result: model_instance, errors: model_instance.validation_errors)
          end

          def possible_errors
            return super if parent_declaration_data == expected_type_symbol

            mutable = if parent_declaration_data.is_a?(::Hash) && parent_declaration_data.key?(:mutable)
                        parent_declaration_data[:mutable]
                      else
                        default_mutable
                      end

            model_class.possible_errors(mutable:)
          end

          def default_mutable = true

          def model_class
            if parent_declaration_data.key?(:model_class)
              model_class_name = parent_declaration_data[:model_class]

              if Object.const_defined?(model_class_name)
                Object.const_get(model_class_name)
              else
                Namespace.current.foobara_lookup_type!(model_class_name).target_class
              end
            elsif parent_declaration_data[:type] != expected_type_symbol
              model_type = type_for_declaration(parent_declaration_data[:type])
              model_type.target_class
            else
              # simplecov:disable
              raise "Missing :model_class in parent_declaration_data for #{parent_declaration_data}"
              # simplecov:enable
            end
          end
        end
      end
    end
  end
end
