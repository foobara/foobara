module Foobara
  module CommandPatternImplementation
    module Concerns
      module Inputs
        class UnexpectedInputValidationError < StandardError; end

        include Concern

        attr_reader :inputs, :raw_inputs

        def initialize(inputs = {})
          @raw_inputs = inputs
          super()
        end

        def method_missing(method_name, *args, &)
          if respond_to_missing_for_inputs?(method_name)
            inputs[method_name]
          else
            # simplecov:disable
            super
            # simplecov:enable
          end
        end

        def respond_to_missing?(method_name, private = false)
          respond_to_missing_for_inputs?(method_name, private) || super
        end

        def respond_to_missing_for_inputs?(method_name, _private = false)
          inputs_type&.element_types&.key?(method_name)
        end

        def cast_and_validate_inputs
          check_against_type = inputs_type

          unless check_against_type
            if raw_inputs.nil? || raw_inputs.empty?
              @inputs = {}
              return
            else
              # Just make an empty attributes type to get a more-helpful error
              # rubocop:disable-next Lint/EmptyBlock
              check_against_type = GlobalDomain.foobara_type_from_declaration {}
            end
          end

          outcome = check_against_type.runner(raw_inputs).process_value

          if outcome.success?
            @inputs = outcome.result
          else
            outcome.errors.each do |error|
              if error.is_a?(Value::DataError)
                add_input_error(error)
              else
                # simplecov:disable
                raise UnexpectedInputValidationError, "Unexpected input validation error: #{error}"
                # simplecov:enable
              end
            end
          end

          if outcome.success?
            @inputs = outcome.result
          end
        end
      end
    end
  end
end
