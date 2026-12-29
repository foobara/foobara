RSpec.describe Foobara::CommandConnector do
  after do
    Foobara.reset_alls
  end

  before do
    Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new

    stub_module :DomainA do
      foobara_domain!
    end

    stub_module :DomainB do
      foobara_domain!
    end

    stub_class(:User, Foobara::Entity) do
      attributes id: :integer, name: :string
      primary_key :id
    end

    stub_class("DomainA::User", Foobara::Entity) do
      attributes id: :integer, name: :string
      primary_key :id
    end

    stub_class("DomainB::User", Foobara::Entity) do
      attributes id: :integer, name: :string
      primary_key :id
    end

    stub_class(:SomeCommand, Foobara::Command) do
      depends_on_entities(User)
    end

    stub_class("DomainA::SomeCommand", Foobara::Command) do
      description "Some Command Description"

      depends_on_entities(User, DomainA::User)
    end

    stub_class("DomainB::SomeCommand", Foobara::Command) do
      depends_on_entities(User, DomainB::User)
    end

    command_connector.connect(SomeCommand)
    command_connector.connect(DomainA::SomeCommand)
    command_connector.connect(DomainB::SomeCommand)
  end

  let(:command_connector) { described_class.new }

  describe "#foobara_manifest" do
    context "when detached" do
      around do |example|
        Foobara::TypeDeclarations.with_manifest_context(detached: true) do
          example.run
        end
      end

      it "converts entities to detached entities" do
        manifest = command_connector.foobara_manifest

        declaration_data = manifest[:type][:"DomainA::User"][:declaration_data]
        expect(declaration_data[:type]).to eq(:detached_entity)
        expect(declaration_data[:model_base_class]).to eq("Foobara::DetachedEntity")
      end
    end
  end
end
