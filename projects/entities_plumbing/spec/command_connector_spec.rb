RSpec.describe Foobara::CommandConnector do
  after do
    Foobara.reset_alls
  end

  let(:command_class) do
    sc = ->(*args, &block) { stub_class(*args, &block) }

    stub_class(:ComputeExponent, Foobara::Command) do
      error_klass = sc.call(:SomeRuntimeError, Foobara::RuntimeError) do
        context :duck
      end

      possible_error error_klass

      inputs exponent: :integer,
             base: :integer
      result :integer

      attr_accessor :exponential

      def execute
        compute

        exponential
      end

      def compute
        self.exponential = 1

        exponent.times do
          self.exponential *= base
        end
      end
    end
  end

  let(:command_connector) do
    described_class.new(default_serializers:, default_pre_commit_transformers:)
  end

  let(:default_serializers) do
    [Foobara::CommandConnectors::Serializers::ErrorsSerializer,
     Foobara::CommandConnectors::Serializers::JsonSerializer]
  end
  let(:default_pre_commit_transformers) { nil }

  let(:base) { 2 }
  let(:exponent) { 3 }

  let(:response) { command_connector.run(full_command_name:, action:, inputs:) }
  let(:parsed_response) { JSON.parse(response.body) }

  let(:action) { "run" }
  let(:full_command_name) { command_class.full_command_name }
  let(:inputs) do
    { base:, exponent: }
  end
  let(:inputs_transformers) { nil }
  let(:result_transformers) { nil }
  let(:inputs_transformers_sugar) { nil }
  let(:errors_transformers) { nil }
  let(:pre_commit_transformers) { nil }
  let(:serializers) { nil }
  let(:response_mutators) { nil }
  let(:request_mutators) { nil }
  let(:aggregate_entities) { nil }
  let(:atomic_entities) { nil }

  describe "#connect" do
    context "when connecting a command that returns sensitive data" do
      before do
        stub_module :SomeOrg do
          foobara_organization!
        end

        stub_module("SomeOrg::SomeDomain") do
          foobara_domain!
        end

        stub_class "SomeOrg::SomeDomain::User", Foobara::Entity do
          attributes do
            id :integer
            password :string, :allow_nil, :sensitive
            username :string, :required
            foo :array do
              bar :string, :sensitive, :allow_nil
              baz :string
            end
          end

          primary_key :id
        end

        stub_class "SomeOrg::SomeDomain::CreateUser", Foobara::Command do
          inputs do
            username :string, :required
            password :string, :sensitive
            foo :array do
              bar :string, :sensitive, :allow_nil
              baz :string
            end
          end

          result SomeOrg::SomeDomain::User

          def execute
            SomeOrg::SomeDomain::User.create(inputs)
          end
        end

        stub_class "SomeOrg::SomeDomain::Login", Foobara::Command do
          inputs do
            username :string, :required
            password :string, :required, :sensitive
          end

          result :string
        end
      end

      it "does not include sensitive input types in the manifest" do
        command_connector.connect(SomeOrg::SomeDomain::CreateUser)
        command_connector.connect(SomeOrg::SomeDomain::Login)

        manifest = command_connector.foobara_manifest

        user_manifest = manifest[:type][:"SomeOrg::SomeDomain::User"]
        declaration_data = user_manifest[:declaration_data]

        expect(
          declaration_data[:attributes_declaration][:element_type_declarations].keys
        ).to contain_exactly(:username, :id, :foo)
      end

      context "when running a command that returns sensitive values" do
        let(:full_command_name) { "SomeOrg::SomeDomain::CreateUser" }
        let(:inputs) do
          {
            username: "foo",
            password: "bar",
            foo: [{ bar: "bar", baz: "baz" }, { baz: "baz2" }]
          }
        end

        let(:serializers) { Foobara::CommandConnectors::Serializers::AggregateSerializer }
        let(:pre_commit_transformers) { Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer }

        before do
          Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
          command_connector.connect(SomeOrg::SomeDomain::CreateUser, serializers:, pre_commit_transformers:)
        end

        it "does not include sensitive output values in the result" do
          expect(response.status).to be(0)
          expect(response.error).to be_nil
          expect(JSON.parse(response.body)).to eq(
            "id" => 1,
            "username" => "foo",
            "foo" => [
              { "baz" => "baz" },
              { "baz" => "baz2" }
            ]
          )
        end

        context "when command can return a thunk" do
          let(:serializers) { [] }
          let(:full_command_name) { "SomeOrg::SomeDomain::FindUser" }
          let(:user) do
            SomeOrg::SomeDomain::CreateUser.run!(
              username: "foo",
              password: "bar",
              foo: [{ bar: "bar", baz: "baz" }, { baz: "baz2" }]
            )
          end
          let(:user_id) do
            user.id
          end
          let(:some_other_user) do
            SomeOrg::SomeDomain::CreateUser.run!(
              username: "baz",
              password: "baz",
              foo: [{ bar: "baz", baz: "baz" }, { baz: "baz" }]
            )
          end
          let(:inputs) do
            { user: user_id }
          end
          let(:pre_commit_transformers) { [] }

          before do
            some_other_user_id = some_other_user.id

            stub_class "SomeOrg::SomeDomain::FindUser", Foobara::Command do
              inputs do
                user SomeOrg::SomeDomain::User
              end

              result SomeOrg::SomeDomain::User

              define_method :execute do
                SomeOrg::SomeDomain::User.thunk(some_other_user_id)
              end
            end

            command_connector.connect(SomeOrg::SomeDomain::FindUser)
          end

          it "returns a thunk but in the command connector's namespace" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(some_other_user.id)
          end
        end

        context "when nothing in the array needs to be changed" do
          let(:inputs) do
            {
              username: "foo",
              password: "bar",
              foo: [{ baz: "baz" }, { baz: "baz2" }]
            }
          end

          it "does not include sensitive output values in the result" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(
              "id" => 1,
              "username" => "foo",
              "foo" => [
                { "baz" => "baz" },
                { "baz" => "baz2" }
              ]
            )
          end
        end

        context "when nothing in the record needs to be changed" do
          let(:inputs) do
            {
              username: "foo",
              foo: []
            }
          end

          it "does not include sensitive output values in the result" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(
              "id" => 1,
              "username" => "foo",
              "foo" => []
            )
          end
        end

        context "when entity is a detached entity" do
          let(:full_command_name) { "BuildSomeDetachedEntity" }
          let(:inputs) do
            {
              id: 1,
              username: "foo",
              password: "bar",
              foo: [{ bar: "bar", baz: "baz" }, { baz: "baz2" }]
            }
          end

          before do
            stub_class "SomeDetachedEntity", Foobara::DetachedEntity do
              attributes do
                id :integer
                password :string, :allow_nil, :sensitive
                username :string, :required
                foo :array do
                  bar :string, :sensitive, :allow_nil
                  baz :string
                end
              end

              primary_key :id
            end

            stub_class "BuildSomeDetachedEntity", Foobara::Command do
              inputs do
                id :integer, :required
                username :string, :required
                password :string, :sensitive
                foo :array do
                  bar :string, :sensitive, :allow_nil
                  baz :string
                end
              end

              result SomeDetachedEntity

              def execute
                SomeDetachedEntity.new(inputs)
              end
            end

            command_connector.connect(BuildSomeDetachedEntity, serializers:, pre_commit_transformers:)
          end

          it "does not include sensitive output values in the result" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(
              "id" => 1,
              "username" => "foo",
              "foo" => [
                { "baz" => "baz" },
                { "baz" => "baz2" }
              ]
            )
          end
        end
      end

      describe "#all_exposed_type_names" do
        it "includes the entity names" do
          command_connector.connect(SomeOrg::SomeDomain::CreateUser)
          expect(command_connector.all_exposed_type_names).to include("SomeOrg::SomeDomain::User")
        end
      end
    end
  end

  describe "#run_command" do
    before do
      command_connector.connect(
        command_class,
        inputs: inputs_transformers_sugar,
        inputs_transformers:,
        result_transformers:,
        errors_transformers:,
        serializers:,
        response: response_mutators,
        request: request_mutators,
        pre_commit_transformers:,
        aggregate_entities:,
        atomic_entities:
      )
    end

    context "when command takes no inputs and returns an entity" do
      let(:command_class) do
        stub_class :User, Foobara::Entity do
          attributes do
            id :integer
            username :string, :required
          end
          primary_key :id
        end

        stub_class :CreateUser, Foobara::Command do
          inputs { username :string, :required }
          result User

          def execute
            create_user
            user
          end

          attr_accessor :user

          def create_user
            self.user = User.create(inputs)
          end
        end

        stub_class(:FindFirstUser, Foobara::Command) do
          result :User

          def execute
            find_first_user
            user
          end

          attr_accessor :user

          def find_first_user
            self.user = User.first
          end
        end
      end
      let(:inputs) { nil }
      let(:user_id) { CreateUser.run!(username: "foo").id }

      before do
        Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new

        user_id
      end

      it "returns the expected record" do
        expect(response.status).to be(0)
        expect(parsed_response).to be(user_id)
      end
    end

    context "with default transformers" do
      before do
        identity = proc { |x| x }

        command_connector.add_default_inputs_transformer(identity)
        command_connector.add_default_result_transformer(identity)
        command_connector.add_default_errors_transformer(identity)
        command_connector.add_default_pre_commit_transformer(identity)
      end

      it "runs the command" do
        expect(response.status).to be(0)
        expect(response.body).to eq("8")
      end
    end

    context "with a response mutator" do
      let(:full_command_name) { "SomeCommand" }
      let(:response_mutators) { [response_mutator] }
      let(:response_mutator) { response_mutator_class }

      let(:command_class) do
        stub_class(:SomeCommand, Foobara::Command) do
          inputs value: :string
          result foo: :string, bar: :string

          def execute
            { foo: "foo #{value}", bar: "bar #{value}" }
          end
        end
      end

      let(:inputs) { { value: "some value" } }

      let(:response_mutator_class) do
        stub_class("ChangeBarToBazMutator", Foobara::CommandConnectors::ResponseMutator) do
          def result_type_declaration_from(result_type)
            new_declaration = Foobara::Util.deep_dup(result_type.declaration_data)
            element_type_declarations = new_declaration[:element_type_declarations]

            old_bar = element_type_declarations.delete(:bar)

            element_type_declarations[:baz] = old_bar

            new_declaration
          end

          def mutate(response)
            bar = response.body.delete(:bar)
            response.body[:baz] = bar
          end
        end
      end

      it "mutates the response and gives an expected mutated result type in the manifest" do
        manifest = command_connector.foobara_manifest

        expect(manifest[:command][:SomeCommand][:response_mutators]).to eq(["ChangeBarToBazMutator"])

        expect(manifest[:command][:SomeCommand][:result_type]).to eq(
          type: :attributes,
          element_type_declarations: {
            baz: :string,
            foo: :string
          }
        )
        expect(JSON.parse(response.body)).to eq("foo" => "foo some value", "baz" => "bar some value")
      end

      describe "#foobara_manifest" do
        context "when mutator is an instance" do
          let(:response_mutator) { response_mutator_class.new(true) }

          it "mutates the response and gives an expected mutated result type in the manifest" do
            manifest = command_connector.foobara_manifest
            expect(manifest[:command][:SomeCommand][:response_mutators]).to eq(["ChangeBarToBazMutator"])
          end

          context "when mutator is an anonymous instance" do
            let(:response_mutator_class) do
              Class.new(Foobara::CommandConnectors::ResponseMutator) do
                def result_type_declaration_from(result_type)
                  result_type
                end
              end
            end

            it "mutates the response and gives an expected mutated result type in the manifest" do
              manifest = command_connector.foobara_manifest
              expect(manifest[:command][:SomeCommand][:response_mutators].first).to be_a(String)
            end
          end
        end
      end

      context "with two mutators" do
        let(:response_mutators) { [response_mutator_class, another_mutator] }

        let(:another_mutator) do
          stub_class("RemoveFooMutator", Foobara::CommandConnectors::ResponseMutator) do
            def result_type_declaration_from(result_type)
              Foobara::TypeDeclarations::Attributes.reject(result_type.declaration_data, :foo)
            end

            def mutate(response)
              response.body.delete(:foo)
            end
          end
        end

        it "mutates the response and gives an expected mutated result type in the manifest" do
          manifest = command_connector.foobara_manifest

          expect(manifest[:command][:SomeCommand][:result_type]).to eq(
            type: :attributes,
            element_type_declarations: {
              baz: :string
            }
          )
          expect(JSON.parse(response.body)).to eq("baz" => "bar some value")
        end
      end
    end

    context "with various transformers" do
      let(:inputs) { { bbaassee: base, exponent: } }

      let(:inputs_transformers) { [inputs_transformer] }
      let(:inputs_transformer) do
        stub_class(:RandomTransformer, Foobara::Value::Transformer) do
          def transform(inputs)
            {
              base: inputs[:bbaassee],
              exponent: inputs[:exponent]
            }
          end
        end
      end

      let(:result_transformers) { [->(result) { result * 2 }] }
      let(:errors_transformers) { [->(errors) { errors }] }

      context "with multiple transformers" do
        let(:identity) { ->(x) { x } }

        let(:inputs_transformers) { [inputs_transformer] }
        let(:inputs_transformers_sugar) { identity }
        let(:result_transformers) { [->(result) { result * 2 }, identity] }
        let(:errors_transformers) { [identity, identity] }
        let(:pre_commit_transformers) { [identity, identity] }

        it "runs the command and has the expected inputs type" do
          expect(response.status).to be(0)
          expect(response.body).to eq("16")

          transformed_command = command_connector.transformed_command_from_name("ComputeExponent")
          expect(transformed_command.inputs_type.declaration_data).to eq(
            type: :attributes,
            element_type_declarations: {
              base: :integer,
              exponent: :integer
            }
          )
        end

        context "with a typed transformer" do
          let(:identity) do
            stub_class "IdentityTransformer", Foobara::TypeDeclarations::TypedTransformer do
              def from_type_declaration
                to_type
              end

              def transform(value)
                value
              end
            end
          end

          it "runs the command and has the expected inputs type" do
            expect(response.status).to be(0)
            expect(response.body).to eq("16")

            transformed_command = command_connector.transformed_command_from_name("ComputeExponent")
            expect(transformed_command.inputs_type.declaration_data).to eq(
              type: :attributes,
              element_type_declarations: {
                base: :integer,
                exponent: :integer
              }
            )
          end
        end
      end
    end

    context "with allowed rule" do
      context "with an entity input" do
        before do
          Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
        end

        let(:default_pre_commit_transformers) do
          [
            Foobara::CommandConnectors::Transformers::LoadAtomsPreCommitTransformer
          ]
        end

        let(:command_class) do
          user_class

          stub_class(:QueryUser, Foobara::Command) do
            inputs user: User
            result :User

            load_all

            def execute
              user
            end
          end
        end

        let(:full_command_name) { "QueryUser" }
        let(:inputs) { { user: user_id } }

        let(:user_class) do
          stub_class(:User, Foobara::Entity) do
            attributes id: :integer,
                       name: :string,
                       ratings: [:integer],
                       junk: { type: :associative_array, value_type_declaration: :array }
            primary_key :id
          end
        end

        context "when user exists" do
          let(:user_id) do
            User.transaction do
              User.create(name: :whatever)
            end.id
          end

          let(:result_transformers) { [proc(&:attributes)] }

          it "finds the user" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq("id" => user_id, "name" => "whatever")
          end
        end

        context "when not found error" do
          let(:user_id) { 100 }

          it "fails" do
            expect(response.status).to be(1)

            errors = JSON.parse(response.body)

            expect(errors.size).to eq(1)
            expect(errors.map { |e| e["key"] }).to include("data.user.not_found")
          end
        end

        context "with an association" do
          let(:point_class) do
            stub_class :Point, Foobara::Model do
              attributes x: :integer, y: :integer
            end
          end

          let(:referral_class) do
            stub_class(:Referral, Foobara::Entity) do
              attributes id: :integer, email: :email
              primary_key :id
            end
          end

          before do
            User.attributes referral: referral_class, point: point_class
          end

          context "with atomic_entities: true" do
            let(:atomic_entities) { true }

            it "includes the AtomicSerializer" do
              command_manifest = command_connector.foobara_manifest[:command][:QueryUser]
              expect(
                command_manifest[:serializers]
              ).to include("Foobara::CommandConnectors::Serializers::AtomicSerializer")
            end
          end

          context "with AtomicSerializer" do
            let(:serializers) { Foobara::CommandConnectors::Serializers::AtomicSerializer }

            context "when user exists with a referral" do
              let(:user) do
                User.transaction do
                  referral = referral_class.create(email: "Some@email.com")
                  User.create(name: "Some Name", referral:, ratings: [1, 2, 3], point: { x: 1, y: 2 })
                end
              end

              let(:user_id) { user.id }

              let(:referral_id) { user.referral.id }

              it "serializes as an atom" do
                expect(response.status).to be(0)
                expect(JSON.parse(response.body)).to eq(
                  "id" => user_id,
                  "name" => "Some Name",
                  "referral" => referral_id,
                  "ratings" => [1, 2, 3],
                  "point" => { "x" => 1, "y" => 2 }
                )
              end
            end
          end

          context "with AggregateSerializer" do
            let(:serializers) { Foobara::CommandConnectors::Serializers::AggregateSerializer }
            let(:pre_commit_transformers) {
              Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer
            }

            context "when user exists with a referral" do
              let(:command_class) do
                user_class
                referral_class

                stub_class :QueryUser, Foobara::Command do
                  inputs user: User
                  result stuff: [User, Referral]

                  load_all

                  def execute
                    {
                      stuff: [user, user.referral]
                    }
                  end
                end
              end

              let(:user) do
                User.transaction do
                  referral = referral_class.create(email: "Some@email.com")
                  User.create(
                    name: "Some Name",
                    referral:,
                    ratings: [1, 2, 3],
                    point: { x: 1, y: 2 },
                    junk: { [1, 2, 3] => [1, 2, 3] }
                  )
                end
              end

              let(:user_id) { user.id }
              let(:referral_id) {  user.referral.id }

              it "serializes as an aggregate" do
                expect(response.status).to be(0)
                expect(JSON.parse(response.body)).to eq(
                  "stuff" => [
                    {
                      "id" => 1,
                      # TODO: This is kind of crazy that we can only have strings as keys. Should raise exception.
                      "junk" => { "[1, 2, 3]" => [1, 2, 3] },
                      "name" => "Some Name",
                      "point" => { "x" => 1, "y" => 2 },
                      "ratings" => [1, 2, 3],
                      "referral" => { "email" => "some@email.com", "id" => 1 }
                    },
                    {
                      "email" => "some@email.com", "id" => 1
                    }
                  ]
                )
              end

              it "contains pre_commit_transformers in its manifest" do
                command_manifest = Foobara::TypeDeclarations.with_manifest_context(include_processor: true) do
                  command_connector.foobara_manifest[:command][:QueryUser]
                end
                expect(command_manifest[:pre_commit_transformers]).to include(
                  "Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer"
                )
                expect(command_manifest[:serializers]).to include(
                  "Foobara::CommandConnectors::Serializers::AggregateSerializer"
                )
              end

              context "with aggregate serializer as default serializer" do
                let(:aggregate_entities) { nil }
                let(:pre_commit_transformers) { nil }
                let(:serializers) { nil }

                let(:default_serializers) do
                  [
                    Foobara::CommandConnectors::Serializers::AggregateSerializer,
                    Foobara::CommandConnectors::Serializers::ErrorsSerializer,
                    Foobara::CommandConnectors::Serializers::JsonSerializer
                  ]
                end

                let(:default_pre_commit_transformers) do
                  Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer
                end

                it "contains pre_commit_transformers in its manifest" do
                  command_manifest = command_connector.foobara_manifest[:command][:QueryUser]
                  expect(command_manifest[:pre_commit_transformers]).to include(
                    "Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer"
                  )
                  expect(command_manifest[:serializers]).to include(
                    "Foobara::CommandConnectors::Serializers::AggregateSerializer"
                  )
                end

                context "when disabled via aggregate_entities: false" do
                  let(:aggregate_entities) { false }

                  it "does not contain pre_commit_transformers in its manifest" do
                    command_manifest = command_connector.foobara_manifest[:command][:QueryUser]
                    expect(command_manifest[:pre_commit_transformers]).to be_nil

                    expect(
                      command_manifest[:serializers]
                    ).to_not include("CommandConnectors::Serializers::AggregateSerializer")
                  end
                end
              end
            end
          end

          context "with RecordStoreSerializer" do
            let(:serializers) { Foobara::CommandConnectors::Serializers::RecordStoreSerializer }
            let(:aggregate_entities) { true }

            context "when user exists with a referral" do
              let(:user) do
                User.transaction do
                  referral = referral_class.create(email: "Some@email.com")
                  User.create(name: "Some Name", referral:, ratings: [1, 2, 3], point: { x: 1, y: 2 })
                end
              end

              let(:user_id) { user.id }

              let(:referral_id) { user.referral.id }

              it "serializes as a record store" do
                expect(response.status).to be(0)
                expect(JSON.parse(response.body)).to eq(
                  "User" => {
                    "1" => {
                      "id" => 1,
                      "name" => "Some Name",
                      "referral" => 1,
                      "ratings" => [1, 2, 3],
                      "point" => { "x" => 1, "y" => 2 }
                    }
                  },
                  "Referral" => {
                    "1" => {
                      "id" => 1,
                      "email" => "some@email.com"
                    }
                  }
                )
              end
            end
          end
        end
      end

      context "when command returns an entity that has sensitive attributes nested within it" do
        before do
          Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
        end

        let(:default_serializers) do
          [
            Foobara::CommandConnectors::Serializers::AggregateSerializer,
            Foobara::CommandConnectors::Serializers::ErrorsSerializer,
            Foobara::CommandConnectors::Serializers::JsonSerializer
          ]
        end
        # TODO: make this automatic if AggregateSerializer is being used
        let(:pre_commit_transformers) { Foobara::CommandConnectors::Transformers::LoadAggregatesPreCommitTransformer }

        let(:command_class) do
          user_class

          stub_class(:QueryUser, Foobara::Command) do
            inputs user: User
            result :User

            load_all

            def execute
              user
            end
          end
        end

        let(:full_command_name) { "QueryUser" }
        let(:inputs) { { user: user_id } }

        let(:user_class) do
          rating_class
          stub_class(:User, Foobara::Entity) do
            attributes do
              id :integer
              name :string
              ssn :string, :sensitive
              ratings [:Rating]
            end

            primary_key :id
          end
        end

        let(:rating_class) do
          stub_class(:Rating, Foobara::Entity) do
            attributes do
              id :integer
              rating :integer
              secret :string, :sensitive
            end

            primary_key :id
          end
        end

        context "when user exists with a rating" do
          let(:user_id) do
            User.transaction do
              User.create(name: :whatever, ssn: "ssn", ratings: [Rating.create(rating: 1, secret: "secret")])
            end.id
          end

          it "finds the user" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(
              "id" => 1,
              "name" => "whatever",
              "ratings" => [{
                "id" => 1,
                "rating" => 1
              }]
            )
          end
        end
      end

      context "when command returns an entity that has delegated attributes" do
        before do
          Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
        end

        let(:default_serializers) do
          [
            Foobara::CommandConnectors::Serializers::ErrorsSerializer,
            Foobara::CommandConnectors::Serializers::AtomicSerializer,
            Foobara::CommandConnectors::Serializers::JsonSerializer
          ]
        end

        # TODO: make this a default based on a flag
        let(:pre_commit_transformers) do
          Foobara::CommandConnectors::Transformers::LoadDelegatedAttributesEntitiesPreCommitTransformer
        end

        let(:command_class) do
          user_class

          stub_class(:CreateUser, Foobara::Command) do
            inputs User.attributes_for_create
            result :User

            def execute
              User.create(inputs)
            end
          end

          stub_class(:QueryUser, Foobara::Command) do
            inputs do
              stuff do
                things :array do
                  auth_user AuthUser, :required
                end
              end
            end

            result do
              stuff2 do
                things2 :array do
                  user User, :required
                end
              end
            end

            load_all

            def execute
              user = User.that_owns(stuff[:things][0][:auth_user])
              { stuff2: { things2: [{ user: }] } }
            end
          end
        end

        let(:full_command_name) { "QueryUser" }
        let(:inputs) do
          {
            stuff: {
              things: [{ auth_user: auth_user_id }]
            }
          }
        end

        let(:user_class) do
          auth_user_class
          stub_class(:User, Foobara::Entity) do
            attributes do
              id :integer
              name :string
              ssn :string, :sensitive
              ssn2 :string, :private
              foo :string
              stuff :private do
                things :array do
                  auth_user AuthUser, :required
                end
              end
            end

            primary_key :id
            delegate_attribute :username, [:stuff, :things, :"0", :auth_user, :username]
          end
        end

        let(:auth_user_class) do
          stub_class(:AuthUser, Foobara::Entity) do
            attributes do
              id :integer
              username :string
            end

            primary_key :id
          end
        end

        context "when user exists" do
          let(:user_id) do
            CreateUser.run!(
              name: :whatever,
              ssn: "123",
              ssn2: "789",
              foo: "bar",
              stuff: {
                things: [
                  { auth_user: auth_user_id }
                ]
              }
            ).id
          end

          let(:username) { "some_username" }
          let(:auth_user_id) do
            AuthUser.transaction do
              AuthUser.create(username:)
            end.id
          end

          before do
            user_id
          end

          it "finds the user and includes delegated attributes" do
            expect(response.status).to be(0)
            expect(JSON.parse(response.body)).to eq(
              "stuff2" => {
                "things2" => [
                  { "user" => {
                    "id" => user_id,
                    "name" => "whatever",
                    "foo" => "bar",
                    "username" => "some_username"
                  } }
                ]
              }
            )
          end

          context "with a simple entity return type" do
            let(:command_class) do
              user_class

              stub_class(:CreateUser, Foobara::Command) do
                inputs User.attributes_for_create
                result :User

                def execute
                  User.create(inputs)
                end
              end

              stub_class(:QueryUser, Foobara::Command) do
                inputs do
                  stuff do
                    things :array do
                      auth_user AuthUser, :required
                    end
                  end
                end

                result User

                load_all

                def execute
                  User.that_owns(stuff[:things][0][:auth_user])
                end
              end
            end

            it "responds with attributes that include the delegated attributes" do
              expect(response.status).to be(0)
              expect(JSON.parse(response.body)).to eq(
                "id" => 1,
                "name" => "whatever",
                "username" => "some_username",
                "foo" => "bar"
              )
            end
          end
        end
      end

      describe "connector manifest" do
        describe "#manifest" do
          let(:manifest) { command_connector.foobara_manifest }

          context "with an entity input" do
            before do
              Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
            end

            after do
              Foobara.reset_alls
            end

            let(:command_class) do
              user_class

              stub_class :QueryUser, Foobara::Command do
                description "Queries a user"
                inputs user: User.entity_type
                result :User
              end
            end

            let(:full_command_name) { "QueryUser" }
            let(:inputs) { { user: user_id } }

            let(:serializers) {
              [proc(&:attributes)]
            }

            let(:user_class) do
              stub_class :User, Foobara::Entity do
                attributes id: :integer, name: :string
                primary_key :id
              end
            end

            it "returns metadata about the types referenced in the commands" do
              expect(
                manifest[:type].keys
              ).to contain_exactly(:User, :array, :associative_array, :atomic_duck, :attributes, :detached_entity,
                                   :duck, :duckture, :entity, :integer, :model, :number, :string, :symbol)
            end

            context "with manifest path" do
              let(:inputs) { {} }
              let(:action) { "manifest" }

              it "includes types" do
                expect(response.status).to be(0)
                json = JSON.parse(response.body)
                expect(json["type"].keys).to include("User")
              end
            end

            context "with list path" do
              let(:inputs) { {} }
              let(:action) { "list" }

              it "lists commands" do
                expect(response.status).to be(0)
                json = JSON.parse(response.body)

                expect(json).to eq([["QueryUser", nil]])
              end

              context "when verbose" do
                # TODO: would be nice to not have to do =true here...
                let(:inputs) { { verbose: true } }

                it "lists commands" do
                  expect(response.status).to be(0)
                  json = JSON.parse(response.body)

                  expect(json).to eq([["QueryUser", "Queries a user"]])
                end
              end
            end

            context "with describe_type path" do
              let(:inputs) { {} }
              let(:full_command_name) { "User" }
              let(:action) { "describe_type" }

              it "includes types" do
                expect(response.status).to be(0)
                json = JSON.parse(response.body)
                expect(json["declaration_data"]["name"]).to eq("User")
              end
            end
          end
        end
      end
    end

    describe "#patch_up_broken_parents_for_errors_with_missing_command_parents" do
      let(:fixture_path) {
        "#{__dir__}/fixtures/command_connectors/manifest_with_errors_with_missing_command_parents.yaml"
      }
      let(:manifest_hash) do
        YAML.load_file(fixture_path, aliases: true)
      end

      it "fixes busted parents by leapfrogging them and patching up scoped paths/names" do
        error_manifest = manifest_hash[:error][:"Foobara::Auth::FindUser::UserNotFoundError"]

        expect(error_manifest[:scoped_path]).to eq(["UserNotFoundError"])
        expect(error_manifest[:parent]).to eq([:command, "Foobara::Auth::FindUser"])
        expect(error_manifest[:scoped_prefix]).to be_nil
        expect(error_manifest[:scoped_name]).to eq("UserNotFoundError")

        # TODO: figure out how to set up this situation instead of directly passing a manifest
        # hash to a private method
        patched_up_manifest = command_connector.__send__(
          :patch_up_broken_parents_for_errors_with_missing_command_parents,
          manifest_hash
        )

        patched_up_error_manifest = patched_up_manifest[:error][:"Foobara::Auth::FindUser::UserNotFoundError"]

        expect(patched_up_error_manifest[:scoped_path]).to eq(["FindUser", "UserNotFoundError"])
        expect(patched_up_error_manifest[:parent]).to eq([:domain, "Foobara::Auth"])
        expect(patched_up_error_manifest[:scoped_prefix]).to eq(["FindUser"])
        expect(patched_up_error_manifest[:scoped_name]).to eq("FindUser::UserNotFoundError")
      end
    end
  end
end
