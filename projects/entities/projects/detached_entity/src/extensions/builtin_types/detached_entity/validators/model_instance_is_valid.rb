module Foobara
  module BuiltinTypes
    module DetachedEntity
      module Validators
        class ModelInstanceIsValid < Model::Validators::ModelInstanceIsValid
          def expected_type_symbol
            :detached_entity
          end

          def default_mutable = false
        end
      end
    end
  end
end
