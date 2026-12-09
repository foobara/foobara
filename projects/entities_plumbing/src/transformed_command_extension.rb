module Foobara
  module EntitiesPlumbing
    module TransformedCommandExtension
      def transform_outcome
        # this gives us primary keys
        flush_transactions
        super
      end

      def run_command
        apply_pre_commit_transformers
        super
      end

      def flush_transactions
        request.opened_transactions&.reverse&.each(&:flush!)
      end

      def apply_pre_commit_transformers
        if pre_commit_transformer
          command.before_commit_transaction do |**|
            if pre_commit_transformer.applicable?(self)
              pre_commit_transformer.process_value!(self)
            end
          end
        end
      end
    end
  end
end
