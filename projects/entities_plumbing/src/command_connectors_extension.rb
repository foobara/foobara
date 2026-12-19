module Foobara
  module EntitiesPlumbing
    module CommandConnectorsExtension
      module ClassMethods
        def to_auth_user_mapper(object)
          if object.is_a?(::Class) && object < Foobara::Entity
            TypeDeclarations::TypedTransformer.subclass(to: object) do |authenticated_user|
              object.that_owns(authenticated_user)
            end.instance
          else
            super
          end
        end
      end

      def initialize(default_pre_commit_transformers: nil, **, &block)
        # definitely awkward to do it this way... we need to make sure the
        # precommit transformers are installed before we run the DSL with `command` methods
        super(**) do
          Util.array(default_pre_commit_transformers).each do |pre_commit_transformer|
            add_default_pre_commit_transformer(pre_commit_transformer)
          end

          instance_eval(&block) if block
        end
      end

      def add_default_pre_commit_transformer(transformer)
        command_registry.add_default_pre_commit_transformer(transformer)
      end

      def build_and_run_command(request)
        request.open_transaction
        request.use_transaction do
          super
        end
      ensure
        if (request.response || request).outcome&.success?
          request.commit_transaction_if_open
        else
          request.rollback_transaction
        end
      end
    end
  end
end
