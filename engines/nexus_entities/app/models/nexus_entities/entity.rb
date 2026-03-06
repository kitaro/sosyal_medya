module NexusEntities
  class Entity < ApplicationRecord
    ENTITY_TYPES = %w[company place event project].freeze
    VISIBILITIES = %w[public followers private].freeze

    # Ortak roller (tüm entity türleri için geçerli)
    COMMON_ROLES = %w[owner admin member].freeze

    # Türe özel roller
    TYPE_ROLES = {
      "company" => %w[manager employee intern],
      "place"   => %w[manager staff guide],
      "event"   => %w[moderator speaker volunteer attendee],
      "project" => %w[maintainer contributor tester]
    }.freeze

    belongs_to :owner, class_name: "::User"
    has_many :memberships, class_name: "NexusEntities::EntityMembership", dependent: :destroy
    has_many :members, through: :memberships, source: :user
    has_many :outgoing_connections, class_name: "NexusEntities::EntityConnection",
             foreign_key: :source_entity_id, dependent: :destroy
    has_many :incoming_connections, class_name: "NexusEntities::EntityConnection",
             foreign_key: :target_entity_id, dependent: :destroy

    validates :name, presence: true, length: { maximum: 200 }
    validates :slug, presence: true, uniqueness: true, length: { minimum: 2, maximum: 100 },
              format: { with: /\A[a-z0-9]+(?:-[a-z0-9]+)*\z/, message: "must be lowercase alphanumeric with hyphens" }
    validates :entity_type, presence: true, inclusion: { in: ENTITY_TYPES }
    validates :visibility, inclusion: { in: VISIBILITIES }
    validates :description, length: { maximum: 2000 }, allow_blank: true
    validates :website, length: { maximum: 500 }, allow_blank: true

    before_validation :generate_slug, on: :create, if: -> { slug.blank? }

    scope :by_type, ->(type) { where(entity_type: type) if type.present? }
    scope :visible_to_public, -> { where(visibility: "public") }
    scope :search_by_name, ->(q) {
      where("nexus_entities_entities.name ILIKE ?", "%#{sanitize_sql_like(q)}%") if q.present?
    }

    def company? = entity_type == "company"
    def place?   = entity_type == "place"
    def event?   = entity_type == "event"
    def project? = entity_type == "project"

    def allowed_roles
      COMMON_ROLES + (TYPE_ROLES[entity_type] || [])
    end

    def managed_by?(user)
      return false unless user
      owner_id == user.id || memberships.exists?(user_id: user.id, role: %w[admin owner])
    end

    private

    def generate_slug
      base = name.to_s.parameterize
      self.slug = base
      counter = 1
      while self.class.where(slug: slug).exists?
        self.slug = "#{base}-#{counter}"
        counter += 1
      end
    end
  end
end
