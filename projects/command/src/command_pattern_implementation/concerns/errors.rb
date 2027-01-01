module Foobara
  module CommandPatternImplementation
    module Concerns
      module Errors
        include Concern

        module ClassMethods
          def lookup_input_error_class(symbol, path)
            key = ErrorKey.new(symbol:, path:, category: :data)
            key = key.to_s_type

            unless error_context_type_map.key?(key)
              # simplecov:disable
              raise "No error class was registered for #{key}"
              # simplecov:enable
            end

            error_context_type_map[key].error_class
          end

          def lookup_runtime_error_class(symbol)
            key = ErrorKey.new(symbol:, category: :runtime)
            key = key.to_s_type

            unless error_context_type_map.key?(key)
              # simplecov:disable
              raise "No error class was registered for #{key}"
              # simplecov:enable
            end

            error_context_type_map[key].error_class
          end

          def lookup_error_class(key)
            unless error_context_type_map.key?(key)
              key = ErrorKey.to_s_type(key)
            end

            unless error_context_type_map.key?(key)
              # simplecov:disable
              raise "No error class was registered for #{key}"
              # simplecov:enable
            end

            error_context_type_map[key].error_class
          end
        end

        attr_reader :error_collection

        def initialize(...)
          @error_collection = ErrorCollection.new
          super
        end

        def has_errors?
          error_collection.has_errors?
        end

        private

        def add_error(error, halt: true)
          error = process_error(error)
          error_collection.add_error(error)

          halt! if halt

          error
        end

        def add_input_error(*args,
                            halt: state_machine.attempting_transition == :run_execute,
                            **opts)
          error = if args.size == 1 && opts.empty?
                    error = args[0]

                    unless error.is_a?(Value::DataError)
                      # simplecov:disable
                      raise ArgumentError, "expected an DataError or keyword arguments to construct one"
                      # simplecov:enable
                    end

                    error
                  elsif args.empty? || (args.size == 1 && args[0].is_a?(Hash))
                    error_args = opts.merge(args[0] || {})
                    symbol = error_args[:symbol]
                    path = error_args[:input] || error_args[:path]

                    error_args = error_args.except(:input)

                    unless symbol
                      # simplecov:disable
                      raise ArgumentError, "missing error symbol"
                      # simplecov:enable
                    end

                    unless path
                      # simplecov:disable
                      raise ArgumentError, "missing input"
                      # simplecov:enable
                    end

                    error_class = self.class.lookup_input_error_class(symbol, path)
                    error_class.new(**error_args, path:)
                  elsif [2, 3].include?(args.size)
                    input, symbol, message = args
                    context = opts

                    if symbol.is_a?(::Class) && symbol < Foobara::Error
                      error_class = symbol
                      symbol = error_class.symbol
                    else
                      error_class = self.class.lookup_input_error_class(symbol, input)
                    end

                    error_class.new(path: input, symbol:, context:, message:)
                  else
                    # simplecov:disable
                    raise ArgumentError,
                          "Invalid arguments given. Expected an error or args for an error"
                    # simplecov:enable
                  end

          add_error(error, halt:)
        end

        def add_subcommand_error(subcommand, error)
          error.runtime_path = [subcommand.class.full_command_symbol, *Util.array(error.runtime_path)]
          add_error(error)
        end

        def add_runtime_error(*args, halt: true, **opts)
          error = if args.size == 1 && opts.empty? && (
            args[0].is_a?(::Class) ||
              args[0].is_a?(Foobara::RuntimeError) ||
              args[0].is_a?(Foobara::DataError)
          )
                    error = args[0]

                    if error.is_a?(::Class) && error < Foobara::RuntimeError
                      error = error.new
                    end

                    if !error.is_a?(Foobara::RuntimeError) &&
                       !error.is_a?(Foobara::DataError)
                      # simplecov:disable
                      raise ArgumentError,
                            "expected a Foobara::RuntimeError or keyword arguments to construct one"
                      # simplecov:enable
                    end

                    error
                  elsif args.empty? || (args.size == 1 && args[0].is_a?(Hash))
                    error_args = opts.merge(args[0] || {})
                    symbol = error_args[:symbol]

                    unless symbol
                      # simplecov:disable
                      raise ArgumentError, "missing error symbol"
                      # simplecov:enable
                    end

                    error_class = self.class.lookup_runtime_error_class(symbol)
                    error_class.new(**error_args)
                  elsif args.is_a?(::Array) && [1, 2].include?(args.size)
                    symbol, message = args
                    context = opts

                    error_class = self.class.lookup_runtime_error_class(symbol)
                    error_class.new(symbol:, context:, message:)
                  else
                    # simplecov:disable
                    raise ArgumentError, "Invalid arguments given. Expected an error or args/opts to build error"
                    # simplecov:enable
                  end

          add_error(error, halt:)
        end

        def process_error(error)
          return error unless error.runtime_path.empty?

          context = error.context

          error_class = self.class.lookup_error_class(error.key)
          context_type = error_class.context_type

          error.context = context_type.process_value!(context || {})

          error
        end
      end
    end
  end
end
