RSpec.describe Foobara::CommandConnector do
  after { Foobara.reset_alls }

  let(:command_class) do
    stub_class(:ComputeExponent, Foobara::Command) do
      inputs exponent: :integer, base: :integer
      result :integer

      attr_accessor :exponential

      def execute
        compute
        exponential
      end

      def compute
        self.exponential = 1

        exponent.times { self.exponential *= base }
      end
    end
  end

  let(:command_connector) do
    described_class.new(authenticator:, default_serializers:)
  end

  let(:authenticator) { nil }
  let(:default_serializers) do
    [Foobara::CommandConnectors::Serializers::ErrorsSerializer,
     Foobara::CommandConnectors::Serializers::JsonSerializer]
  end

  let(:base) { 2 }
  let(:exponent) { 3 }

  let(:response) { command_connector.run(full_command_name:, action:, inputs:) }
  let(:parsed_response) { JSON.parse(response.body) }

  let(:action) { "run" }
  let(:full_command_name) { "ComputeExponent" }
  let(:inputs) do
    { base:, exponent: }
  end
  let(:requires_authentication) { nil }

  describe "#run_command" do
    before do
      command_connector.connect(command_class, requires_authentication:)
    end

    context "with multiple authenticators to choose from" do
      let(:authenticator_a) do
        stub_class("NotApplicableAuthenticator", Foobara::CommandConnector::Authenticator) do
          def initialize
            super(symbol: :a, &proc { "a" })
          end

          def applicable?(_request) = false
        end
      end

      let(:authenticator_b) do
        stub_class("ApplicableAuthenticator", Foobara::CommandConnector::Authenticator) do
          def initialize
            super(symbol: :b, &proc { "b" })
          end
        end
      end

      let(:authenticator) { [authenticator_a, authenticator_b] }
      let(:requires_authentication) { true }

      it "chooses the applicable authenticator" do
        expect(response.status).to be(0)
        expect(response.command.authenticated_user).to eq("b")
        expect(parsed_response).to eq(8)
      end
    end
  end
end
