module Foobara
  module CommandPatternImplementation
    module Concerns
      module Runtime
        include Concern

        class CannotHaltWithoutAddingErrors < StandardError; end
        class Halt < StandardError; end

        module ClassMethods
          def run(...)
            new(...).run
          end

          def run!(...)
            new(...).run!
          end
        end

        attr_reader :outcome, :exception
        attr_accessor :raw_result

        def run!
          run.result!
        end

        def run
          Foobara::Namespace.use self.class do
            _run_all_steps
          end

          @outcome
        rescue Halt
          return outcome if state_machine.currently_errored?

          if error_collection.empty?
            # simplecov:disable
            raise CannotHaltWithoutAddingErrors, "Cannot halt without adding errors first. " \
                                                 "Either add errors or use error! transition instead."
            # simplecov:enable
          end

          state_machine.fail!

          @outcome = Outcome.errors(error_collection)
        rescue
          unless state_machine.in_terminal_state?
            # This typically shouldn't be in a terminal state but could be
            # if an on_* command/handler explodes
            state_machine.error!
          end

          raise
        end

        def success?
          outcome&.success?
        end

        def halt!
          raise Halt
        end

        private

        def _run_all_steps
          # TODO: start moving tests that depend on entities_plumbing into entities_plumbing
          # so that we can hit this code path naturally by not requiring entities_plumbing
          # in this project
          # simplecov:disable
          invoke_with_callbacks_and_transition([
                                                 :cast_and_validate_inputs,
                                                 :validate,
                                                 :run_execute,
                                                 :succeed
                                               ])
          # simplecov:enable
        end

        def run_execute
          self.raw_result = execute
          result = process_result_using_result_type(raw_result)
          @outcome = Outcome.success(result)
        end

        def execute
        end

        def succeed
          # noop but for now helpful for carrying out state transition
        end

        def validate
          # can override if desired, default is a no-op
        end

        def invoke_with_callbacks_and_transition(transition_or_transitions)
          result = nil

          if transition_or_transitions.is_a?(Array)
            transition_or_transitions.each do |transition|
              result = invoke_with_callbacks_and_transition(transition)
            end
          else
            transition = transition_or_transitions

            # this normally should not be in a terminal state but can be if a on_* callback explodes
            unless state_machine.in_terminal_state?
              state_machine.perform_transition!(transition) do
                result = __send__(transition)
                halt! if has_errors?
              end
            end
          end

          result
        end
      end
    end
  end
end
