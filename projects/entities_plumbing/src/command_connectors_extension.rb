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
