RSpec.describe Foobara::TypeDeclarations::Handlers::RegisteredTypeDeclaration do
  let(:handler) { described_class.instance }

  describe "#process_value" do
    context "when there is no registered type symbol" do
      let(:strict_type_declaration) do
        Foobara::TypeDeclarations.strict do
          Foobara::TypeDeclaration.new(:non_existent_type)
        end
      end

      it "gives an error" do
        outcome = handler.process_value(strict_type_declaration)

        expect(outcome).to_not be_success

        expect(outcome.errors.size).to eq(1)

        error = outcome.errors.first

        expect(error).to be_a(described_class::NotRegisteredError)
        expect(error.context).to be(:non_existent_type)
        expect(error.message).to eq("Not registered: non_existent_type")
      end
    end
  end
end
