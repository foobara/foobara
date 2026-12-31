RSpec.describe "mutable/immutable model inputs for commands" do
  after { Foobara.reset_alls }

  before do
    stub_class :User, Foobara::Model do
      attributes do
        name :string, :required
        fan_count :integer, default: 0, max: 10
      end
    end

    stub_class(:Fan, Foobara::Model) do
      attributes do
        owner User
        is_active :boolean, default: true
        fan_of [User], default: []
        attrs do
          foo :symbol, :required
          bar [:integer]
          duckfoo :duck
          duckbar [:duck]
        end
      end
    end

    stub_class :BuildUser, Foobara::Command do
      inputs User.attributes_type
      result User

      def execute
        build_user

        user
      end

      attr_accessor :user

      def build_user
        self.user = User.new(inputs)
      end
    end

    stub_class :BuildFan, Foobara::Command do
      inputs_type_declaration = Foobara::Util.deep_dup(Fan.attributes_type.declaration_data)
      element_type_declarations = inputs_type_declaration[:element_type_declarations]
      element_type_declarations[:fan_of][:element_type_declaration] = { type: :User, mutable: ["fan_count"] }
      element_type_declarations[:owner] = { mutable: false, type: element_type_declarations[:owner] }

      inputs inputs_type_declaration
      result Fan

      def execute
        build_fan
        increment_fan_count

        fan
      end

      attr_accessor :fan

      def build_fan
        self.fan = Fan.new(inputs)
      end

      def increment_fan_count
        fan.fan_of.each do |user|
          user.fan_count += 1
        end
      end
    end
  end

  context "when creating with bad mutable value" do
    it "raises an error" do
      expect {
        BuildFan.domain.foobara_type_from_declaration(
          type: User,
          mutable: :bad_attribute_name
        )
      }.to raise_error(
        Foobara::TypeDeclarations::Handlers::ExtendRegisteredModelTypeDeclaration::MutableValidator::
            InvalidMutableValueGivenError
      )
    end
  end

  describe ".possible_errors" do
    it "does not include errors for nested models" do
      user1 = BuildUser.run!(name: "Some User1")
      user2 = BuildUser.run!(name: "Some User2")

      BuildFan.run!(attrs: { foo: :bar }, fan_of: [user1])
      BuildFan.run!(attrs: { foo: :baz }, fan_of: [user1, user2])
      BuildFan.run!(attrs: { foo: :foo })

      expect(user1.fan_count).to eq(2)
      expect(user2.fan_count).to eq(1)

      expect(BuildUser.possible_errors.to_h { |p| [p.key.to_sym, p.error_class] }).to eq(
        "data.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.missing_required_attribute":
          Foobara::BuiltinTypes::Attributes::SupportedValidators::Required::MissingRequiredAttributeError,
        "data.unexpected_attributes":
          Foobara::BuiltinTypes::Attributes::SupportedProcessors::ElementTypeDeclarations::UnexpectedAttributesError,
        "data.name.missing_required_attribute":
          Foobara::BuiltinTypes::Attributes::SupportedValidators::Required::MissingRequiredAttributeError,
        "data.name.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_count.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_count.max_exceeded": Foobara::BuiltinTypes::Number::SupportedValidators::Max::MaxExceededError
      )

      expect(BuildFan.possible_errors.to_h { |p| [p.key.to_sym, p.error_class] }).to eq(
        "data.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.unexpected_attributes":
          Foobara::BuiltinTypes::Attributes::SupportedProcessors::ElementTypeDeclarations::UnexpectedAttributesError,
        "data.is_active.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.owner.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_of.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_of.#.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_of.#.fan_count.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.fan_of.#.fan_count.max_exceeded":
          Foobara::BuiltinTypes::Number::SupportedValidators::Max::MaxExceededError,
        "data.attrs.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.missing_required_attribute":
          Foobara::BuiltinTypes::Attributes::SupportedValidators::Required::MissingRequiredAttributeError,
        "data.attrs.unexpected_attributes":
          Foobara::BuiltinTypes::Attributes::SupportedProcessors::ElementTypeDeclarations::UnexpectedAttributesError,
        "data.attrs.foo.missing_required_attribute":
          Foobara::BuiltinTypes::Attributes::SupportedValidators::Required::MissingRequiredAttributeError,
        "data.attrs.foo.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.bar.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.bar.#.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.duckfoo.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.duckbar.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError,
        "data.attrs.duckbar.#.cannot_cast": Foobara::Value::Processor::Casting::CannotCastError
      )
    end
  end
end
