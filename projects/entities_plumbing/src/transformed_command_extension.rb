module Foobara
  module EntitiesPlumbing
    module TransformedCommandExtension
      module ClassMethods
        attr_accessor :pre_commit_transformers

        def subclass(*, pre_commit_transformers:, **)
          super(*, **).tap do |klass|
            klass.pre_commit_transformers = Util.array(pre_commit_transformers)
          end
        end

        def foobara_manifest
          pre_commit_transformers = processors_to_manifest_symbols(self.pre_commit_transformers)

          is_nil = pre_commit_transformers.nil?
          is_empty = (
            pre_commit_transformers.is_a?(::Hash) || pre_commit_transformers.is_a?(::Array)
          ) && pre_commit_transformers.empty?

          if is_nil || is_empty
            super
          else
            super.merge(pre_commit_transformers:)
          end
        end
      end

      def apply_allowed_rule_after_transition = :after_load_records

      def pre_commit_transformers
        self.class.pre_commit_transformers
      end

      # TODO: memoize
      def pre_commit_transformer
        return nil if pre_commit_transformers.empty?

        transformers = self.class.transformers_to_processors(
          pre_commit_transformers,
          nil,
          declaration_data: self
        )

        if transformers.size == 1
          transformers[0]
        else
          Value::Processor::Pipeline.new(processors: transformers)
        end
      end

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
