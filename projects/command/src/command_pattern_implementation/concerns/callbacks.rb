require_relative "../../state_machine"

module Foobara
  module CommandPatternImplementation
    module Concerns
      module Callbacks
        class OnCommandMismatchError < StandardError; end

        include Concern

        module ClassMethods
          def state_machine_callback_registry
            return @state_machine_callback_registry if defined?(@state_machine_callback_registry)

            @state_machine_callback_registry = if superclass.respond_to?(:state_machine_callback_registry)
                                                 Callback::Registry::ChainedConditioned.new(
                                                   superclass.state_machine_callback_registry
                                                 )
                                               else
                                                 Callback::Registry::Conditioned.new(
                                                   from: Foobara::Command::StateMachine.states,
                                                   transition: Foobara::Command::StateMachine.transitions,
                                                   to: Foobara::Command::StateMachine.states
                                                 )
                                               end
          end

          def remove_all_callbacks
            Foobara::Command::StateMachine.remove_all_callbacks
            if defined?(@state_machine_callback_registry)
              remove_instance_variable(:@state_machine_callback_registry)
            end
          end
        end

        def state_machine_callback_registry = state_machine.callback_registry
      end
    end

    class << self
      def install_on_callbacks
        [self, ClassMethods].each do |target|
          [:fail, :error, :succeed, :fail_or_error].each do |transition|
            target.define_method "on_#{transition}" do |on_command_class = nil, &block|
              if on_command_class
                klass = target == ClassMethods ? self : self.class
                allowed = klass.inputs_type.element_types.keys
                expected = on_command_class.inputs_type.element_types.keys
                not_allowed = expected - allowed

                if not_allowed.any?
                  raise Concerns::Callbacks::OnCommandMismatchError,
                        "on_* callback command input mismatch: " \
                        "#{not_allowed} is not in #{allowed} " \
                        "so cannot call #{on_command_class} from #{klass}. " \
                        "Consider using a block form instead."
                end

                send "after_#{transition}" do |command:, **|
                  on_command_inputs = command.inputs.slice(*expected)
                  on_command_class.run!(on_command_inputs)
                end
              else
                send("after_#{transition}") { |command:, **| command.instance_exec(&block) }
              end
            end
          end
        end
      end

      def install_state_machine_callback_methods
        [self, ClassMethods].each do |target|
          [:before, :after].each do |type|
            target.define_method "#{type}_any_transition" do |&block|
              state_machine_callback_registry.register_callback(type) do |state_machine:, **args|
                block.call(command: state_machine.owner, **args)
              end
            end
          end

          target.define_method "around_any_transition" do |&block|
            state_machine_callback_registry.register_callback(
              :around
            ) do |state_machine:, **args, &do_transition_block|
              block.call(command: state_machine.owner, **args, &do_transition_block)
            end
          end

          target.define_method :error_any_transition do |&block|
            state_machine_callback_registry.register_callback(:error) do |error|
              callback_data = error.callback_data

              state_machine = callback_data[:state_machine]
              command = state_machine.owner
              from = callback_data[:from]
              transition = callback_data[:transition]
              to = callback_data[:to]

              block.call(error:, command:, state_machine:, from:, to:, transition:)
            end
          end
        end

        Foobara::Command::StateMachine.transitions.each do |transition|
          [self, ClassMethods].each do |target|
            [:before, :after].each do |type|
              target.define_method "#{type}_#{transition}" do |&block|
                state_machine_callback_registry.register_callback(
                  type, transition:
                ) do |state_machine:, **args|
                  block.call(command: state_machine.owner, **args)
                end
              end
            end

            target.define_method "around_#{transition}" do |&block|
              state_machine_callback_registry.register_callback(
                :around, transition:
              ) do |state_machine:, **args, &do_transition_block|
                block.call(command: state_machine.owner, **args, &do_transition_block)
              end
            end
          end
        end

        [self, ClassMethods].each do |target|
          [:before, :after, :around].each do |type|
            target.define_method("#{type}_fail_or_error") do |&block|
              send("#{type}_fail", &block)
              send("#{type}_error", &block)
            end
          end
        end
      end
    end
  end
end
