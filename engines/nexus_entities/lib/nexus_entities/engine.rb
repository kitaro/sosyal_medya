module NexusEntities
  class Engine < ::Rails::Engine
    isolate_namespace NexusEntities

    initializer "nexus_entities.factories", after: "factory_bot.set_factory_paths" do
      if defined?(FactoryBot)
        FactoryBot.definition_file_paths << root.join("spec", "factories")
      end
    end

    config.generators do |g|
      g.test_framework :rspec
    end
  end
end
