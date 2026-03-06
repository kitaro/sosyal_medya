Gem::Specification.new do |s|
  s.name        = "nexus_entities"
  s.version     = "0.1.0"
  s.authors     = ["Engin Demir"]
  s.summary     = "NEXUS Entity System — companies, places, events, projects"

  s.files = Dir["{app,config,db,lib}/**/*", "Rakefile"]
  s.require_paths = ["lib"]

  s.add_dependency "rails", ">= 8.0"
end
