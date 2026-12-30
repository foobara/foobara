RSpec.describe Foobara::Domain do
  before do
    Foobara::Persistence.default_crud_driver = Foobara::Persistence::CrudDrivers::InMemory.new
  end

  after { Foobara.reset_alls }

  let(:organization) { stub_module(:SomeOrg) { foobara_organization! } }
  let(:domain) { stub_module(:SomeDomain) { foobara_domain! } }

  describe ".foobara_register_entities" do
    let(:entity_name) { :SomeEntity }
    let(:primary_key) { :id }
    let(:attributes_declaration) do
      { first_name: :string }
    end
    let(:entity_class) { domain.foobara_lookup!(:SomeEntity).target_class }

    it "creates an entity class" do
      domain.foobara_register_entities(entity_name => attributes_declaration)

      expect(entity_class).to be < Foobara::Entity

      entity_class.transaction do
        record = entity_class.create(first_name: "fn")
        expect(record).to be_a(entity_class)
      end
    end

    context "when passing a block" do
      it "creates an entity class" do
        base_entity_class = domain.foobara_register_entity(:Base, "some base entity") do
          id :integer
        end

        domain.foobara_register_entity(entity_name, base_entity_class, "Some description") do
          first_name :string
        end

        expect(entity_class).to be < Foobara::Entity
        expect(entity_class.description).to eq("Some description")

        entity_class.transaction do
          record = entity_class.create(first_name: "fn")
          expect(record).to be_a(entity_class)
        end
      end
    end
  end

  describe ".foobara_register_and_deanonymize_entities" do
    let(:entity_name) { :SomeEntity }
    let(:primary_key) { :id }
    let(:attributes_declaration) do
      {
        first_name: :string
      }
    end
    let(:entity_class) { domain.foobara_lookup!(:SomeEntity).target_class }

    it "creates an entity class" do
      domain.foobara_register_and_deanonymize_entities(entity_name => attributes_declaration)

      expect(entity_class).to be < Foobara::Entity

      entity_class.transaction do
        record = entity_class.create(first_name: "fn")
        expect(record).to be_a(entity_class)
      end
    end

    context "when passing a block" do
      it "creates an entity class" do
        base_entity_class = domain.foobara_register_entity(:Base, "some base entity") do
          id :integer
        end

        domain.foobara_register_entity(entity_name, base_entity_class, "Some description") do
          first_name :string
        end

        expect(entity_class).to be < Foobara::Entity
        expect(entity_class.description).to eq("Some description")

        entity_class.transaction do
          record = entity_class.create(first_name: "fn")
          expect(record).to be_a(entity_class)
        end
      end
    end
  end
end
