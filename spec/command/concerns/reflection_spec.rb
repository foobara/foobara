RSpec.describe Foobara::CommandPatternImplementation::Concerns::Reflection do
  after do
    Foobara.reset_alls
  end

  describe "#types_depended_on" do
    context "when command has no inputs, result, or additional possible errors" do
      let(:command_class) { stub_class(:CommandClass, Foobara::Command) }
      let(:empty_attributes_type) {
        Foobara::GlobalDomain.foobara_type_from_declaration(
          type: :attributes,
          element_type_declarations: {}
        )
      }

      it "has the minimum types depended on possible" do
        expect(command_class.types_depended_on).to match_array(empty_attributes_type.types_depended_on)
      end

      it "is idempotent" do
        first = command_class.types_depended_on
        second = command_class.types_depended_on

        expect(first).to be(second)
      end
    end
  end
end
