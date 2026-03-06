FactoryBot.define do
  factory :entity, class: "NexusEntities::Entity" do
    sequence(:name) { |n| "Entity #{n}" }
    entity_type { "company" }
    visibility { "public" }
    description { "A test entity" }
    association :owner, factory: :user

    trait :place do
      entity_type { "place" }
      location { "Istanbul, Turkey" }
    end

    trait :event do
      entity_type { "event" }
      starts_at { 1.week.from_now }
      ends_at { 2.weeks.from_now }
    end

    trait :project do
      entity_type { "project" }
    end

    trait :private_entity do
      visibility { "private" }
    end

    trait :followers_only do
      visibility { "followers" }
    end
  end

  factory :entity_membership, class: "NexusEntities::EntityMembership" do
    association :entity, factory: :entity
    association :user
    role { "member" }
    started_at { Time.current }
    visibility { "public" }
  end

  factory :entity_connection, class: "NexusEntities::EntityConnection" do
    association :source_entity, factory: :entity
    association :target_entity, factory: :entity
    connection_type { "part_of" }
  end
end
