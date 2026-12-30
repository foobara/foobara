require "foobara/model_attribute_helpers"

module Foobara
  module EntitiesPlumbing
    class << self
      def install!
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::Transactions
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::Entities
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::EntityInputs
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::EntityErrorsType
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::EntityReflection
        CommandPatternImplementation.include CommandPatternImplementation::Concerns::TransactionalRuntime

        if Foobara.project_installed?("command_connectors")
          # simplecov:disable
          install_command_connector_extensions
          # simplecov:enable
        end

        CommandPatternImplementation.install_state_machine_callback_methods
      end

      def new_project_added(new_project)
        # simplecov:disable
        if new_project.symbol == "command_connectors"
          install_command_connector_extensions
        end
        # simplecov: enable
      end

      def add_persistence_states_and_transitions
        original_terminal_states = Command::StateMachine.terminal_states
        original_transition_map = Command::StateMachine.transition_map

        new_transition_map = {}

        new_transition_map[:initialized] = { open_transaction: :transaction_opened }
        new_transition_map[:transaction_opened] = { cast_and_validate_inputs: :inputs_casted_and_validated }
        new_transition_map[:inputs_casted_and_validated] = { load_records: :loaded_records }
        new_transition_map[:loaded_records] = { validate_records: :validated_records }
        new_transition_map[:validated_records] = { validate: :validated_execution }
        new_transition_map[:validated_execution] = {
          run_execute: original_transition_map[:validated_execution][:run_execute]
        }
        new_transition_map[:executing] = { commit_transaction: :transaction_committed }
        new_transition_map[:transaction_committed] = { succeed: :succeeded }

        new_transition_map[new_transition_map.keys] = {
          error: :errored,
          fail: :failed
        }

        [:succeeded, :errored, :failed].each do |state|
          new_transition_map[state] = original_transition_map[state]
        end

        Command::StateMachine.remove_all_callbacks
        Command::StateMachine.allow_recreating_callback_methods

        Command::StateMachine.set_transition_map(
          new_transition_map,
          terminal_states: original_terminal_states
        )
      end

      def install_command_connector_extensions
        class << CommandConnector
          prepend CommandConnectorsExtension::ClassMethods
        end
        CommandConnector.prepend CommandConnectorsExtension

        CommandConnector::Authenticator.include CommandConnector::AuthenticatorMethods
        CommandConnector::Request.include NestedTransactionable
        CommandRegistry::ExposedCommand.prepend CommandRegistry::ExposedCommandEntities

        project_path = "#{__dir__}/../.."

        require_relative "#{project_path}/src/extensions/command_registry"

        Util.require_directory("#{project_path}/src/extensions/command_connector")
        Util.require_directory("#{project_path}/src/serializers")
        Util.require_directory("#{project_path}/src/transformers")
        Util.require_pattern("#{project_path}/src/transformed_command_extension.rb")
        Util.require_pattern("#{project_path}/src/command_registry_extension.rb")

        TransformedCommand.prepend TransformedCommandExtension
        TransformedCommand.singleton_class.prepend TransformedCommandExtension::ClassMethods
        CommandRegistry.prepend CommandRegistryExtension
      end
    end

    add_persistence_states_and_transitions
  end

  project_path = "#{__dir__}/../.."

  Util.require_directory("#{project_path}/src/extensions/command_pattern_implementation")
  Util.require_directory("#{project_path}/src/extensions/command_registry")
  Util.require_pattern("#{project_path}/src/extensions/authenticator_methods.rb")
  Util.require_pattern("#{project_path}/src/command_connectors_extension.rb")
  Util.require_directory("#{project_path}/src/extensions/manifest")

  # We don't know if command_connectors is loaded or not but we have extension files
  # in this project that can only be required if the command_connectors project is loaded
  Foobara.project("entities_plumbing", project_path:, eager_load_src: false)
end
