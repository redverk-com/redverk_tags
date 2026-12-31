# frozen_string_literal: true

# A tag is shared by all projects, so moving an issue keeps its tags. A user only
# gets to know about tags on issues they can see, and about pinned tags.
class RedverkTag < ActiveRecord::Base
  COLORS = 12
  MAX_LENGTH = 60
  FILTERS = %w[redverk_tags redverk_tags_all].freeze

  has_many :taggings, class_name: 'RedverkTagging', foreign_key: :tag_id, dependent: :delete_all

  before_validation :normalize

  validates :name, presence: true, length: { maximum: MAX_LENGTH }
  validate :name_is_free
  validates :color, inclusion: { in: 0...COLORS }

  scope :sorted, -> { order(:name_key) }
  scope :visible, lambda { |user = User.current|
    user.admin? ? all : where(pinned: true).or(where(id: RedverkTagging.visible(user).select(:tag_id)))
  }

  class << self
    # Names from "a, b" or ['a', 'b'], cleaned and without duplicates.
    def parse(value)
      names = value.is_a?(Array) ? value : [value]
      names.flat_map { |n| n.to_s.split(',') }.map { |n| clean(n) }.reject(&:empty?).uniq { |n| key(n) }
    end

    def clean(name)
      name.to_s.scrub('').unicode_normalize(:nfc).gsub(/[[:space:][:cntrl:],]+/, ' ').strip
    end

    def key(name)
      clean(name).downcase
    end

    def named(name)
      find_by(name_key: key(name))
    end

    def find_or_create_named(name)
      named(name) || create!(name: name)
    rescue ActiveRecord::RecordInvalid, ActiveRecord::RecordNotUnique
      # Someone else created it at the same moment.
      named(name) || raise
    end

    # Tags that nobody uses disappear, unless they are pinned.
    def prune(ids)
      where(id: ids, pinned: false).where.not(id: RedverkTagging.select(:tag_id)).delete_all
    end

    def user_can_create?(user = User.current)
      user.admin? || Setting.plugin_redverk_tags['only_admins_create'].to_s != '1'
    end

    # Moves every issue to the target tag and removes the others.
    def merge_into(target, tags)
      sources = tags.reject { |t| t.id == target.id }
      return if sources.empty?

      transaction do
        issue_ids = RedverkTagging.where(tag_id: sources.map(&:id)).distinct.pluck(:issue_id)
        issue_ids -= RedverkTagging.where(tag_id: target.id).pluck(:issue_id)
        issue_ids.each_slice(1000) do |slice|
          RedverkTagging.insert_all(slice.map { |id| { issue_id: id, tag_id: target.id } })
        end
        sources.each do |tag|
          replace_in_saved_queries(tag.name, target.name)
          tag.destroy!
        end
      end
    end

    # Saved queries store tag names, so they have to follow a new name.
    def replace_in_saved_queries(old_name, new_name)
      return if old_name == new_name

      old_key = key(old_name)
      IssueQuery.where('filters LIKE ?', '%redverk_tags%').find_each do |query|
        filters = query.filters.deep_dup
        changed = false
        FILTERS.each do |field|
          values = filters.dig(field, :values)
          next unless values&.any? { |v| key(v) == old_key }

          filters[field][:values] = values.map { |v| key(v) == old_key ? new_name : v }.uniq
          changed = true
        end
        query.update_columns(filters: filters) if changed
      end
    end
  end

  # Changes the name everywhere. If another tag has the name already, they are merged.
  # Returns the tag that is left, or nil if the name isn't valid.
  def rename(new_name)
    existing = self.class.where.not(id: id).find_by(name_key: self.class.key(new_name))
    if existing
      self.class.merge_into(existing, [self])
      return existing
    end

    old_name = name
    transaction do
      next unless update(name: new_name)

      self.class.replace_in_saved_queries(old_name, name)
      self
    end
  end

  def to_s
    name
  end

  private

  def name_is_free
    errors.add(:name, :taken) if self.class.where.not(id: id).exists?(name_key: name_key)
  end

  def normalize
    self.name = self.class.clean(name)
    self.name_key = self.class.key(name)
    # The same name always gets the same color, until an administrator picks one.
    self.color = Zlib.crc32(name_key) % COLORS if new_record? && !color_changed?
  end
end
