require_relative "../../to_type_transformer"

module Foobara
  module TypeDeclarations
    module Handlers
      class RegisteredTypeDeclaration < TypeDeclarationHandler
        class NotRegisteredError < Foobara::Error
          context :symbol

          def message = "Not registered: #{context}"
        end

        # TODO: seems like we have more base classes than we need
        class ToTypeTransformer < TypeDeclarations::ToTypeTransformer
          def transform(strict_type_declaration)
            registered_type(strict_type_declaration)
          end

          def registered_type(strict_type_declaration)
            type = strict_type_declaration.type || strict_type_declaration.base_type

            return type if type

            type_symbol = if strict_type_declaration.reference?
                            strict_type_declaration.declaration_data
                          else
                            strict_type_declaration[:type]
                          end

            type = lookup_type!(type_symbol, mode: Namespace::LookupMode::ABSOLUTE)

            strict_type_declaration.base_type = type
          end

          def target_classes(strict_type_declaration)
            registered_type(strict_type_declaration).target_classes
          end

          def process_value(strict_type_declaration)
            super
          rescue Foobara::Namespace::NotFoundError => e
            raise unless strict_type_declaration.reference?

            type_symbol = strict_type_declaration.declaration_data

            raise if e.symbol != type_symbol

            Outcome.error(NotRegisteredError.new(context: type_symbol))
          end
        end
      end
    end
  end
end
