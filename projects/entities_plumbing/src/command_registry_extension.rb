module Foobara
  module EntitiesPlumbing
    module CommandRegistryExtension
      def apply_defaults(pre_commit_transformers: nil, **)
        super(**).merge(
          pre_commit_transformers: [*pre_commit_transformers, *default_pre_commit_transformers]
        )
      end
    end
  end
end
