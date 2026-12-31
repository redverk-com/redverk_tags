# frozen_string_literal: true

module RedverkTags
  module Patches
    # Tags are assigned by name and written when the issue is saved, like any other
    # attribute. That way validation, history, copying and bulk edit just work.
    module IssuePatch
      def self.prepended(base)
        base.class_eval do
          has_many :redverk_taggings, class_name: 'RedverkTagging', dependent: :delete_all
          has_many :redverk_tags, -> { order(:name_key) }, through: :redverk_taggings, source: :tag

          safe_attributes 'tag_names', 'add_tag_names', 'remove_tag_names',
                          if: ->(issue, user) { issue.new_record? || issue.attributes_editable?(user) }

          validate :validate_redverk_tags
          before_save :touch_for_redverk_tags
          after_save :save_redverk_tags
          before_destroy :remember_redverk_tags, prepend: true
          after_destroy :prune_redverk_tags
        end
      end

      def tag_names
        @redverk_names || redverk_tags.map(&:name)
      end

      def tag_names=(value)
        current = redverk_tags.index_by(&:name_key)
        names = RedverkTag.parse(value).map do |name|
          # Keep the spelling that the tag already has.
          (current[RedverkTag.key(name)] || RedverkTag.named(name))&.name || name
        end
        @redverk_names = names.uniq { |n| RedverkTag.key(n) }.sort_by { |n| RedverkTag.key(n) }
      end

      # For bulk edit: changes some tags and leaves the others.
      def add_tag_names=(value)
        self.tag_names = tag_names + RedverkTag.parse(value)
      end

      def remove_tag_names=(value)
        removed = RedverkTag.parse(value).map { |n| RedverkTag.key(n) }
        self.tag_names = tag_names.reject { |n| removed.include?(RedverkTag.key(n)) }
      end

      # What the issue's history shows.
      def redverk_tag_list
        tag_names.join(', ')
      end

      def journalized_attribute_names
        super + ['redverk_tag_list']
      end

      def copy_from(arg, options = {})
        super
        self.tag_names = @copied_from.tag_names
        self
      end

      def reload(*)
        @redverk_names = nil
        super
      end

      private

      def redverk_tags_changed?
        !@redverk_names.nil? && @redverk_names != redverk_tags.map(&:name)
      end

      def validate_redverk_tags
        return unless redverk_tags_changed?

        added = @redverk_names - redverk_tags.map(&:name)
        added.each do |name|
          if name.length > RedverkTag::MAX_LENGTH
            errors.add(:base, l(:error_redverk_tag_too_long, name: name.truncate(30), count: RedverkTag::MAX_LENGTH))
          end
        end
        return if added.empty? || copy? || RedverkTag.user_can_create?

        known = RedverkTag.visible.where(name_key: added.map { |n| RedverkTag.key(n) }).pluck(:name_key)
        added.reject { |n| known.include?(RedverkTag.key(n)) }.each do |name|
          errors.add(:base, l(:error_redverk_tag_unknown, name: name.truncate(RedverkTag::MAX_LENGTH)))
        end
      end

      def touch_for_redverk_tags
        self.updated_on = current_time_from_proper_timezone if persisted? && redverk_tags_changed?
      end

      def save_redverk_tags
        return if @redverk_names.nil?

        if redverk_tags_changed?
          before = redverk_tags.map(&:id)
          after = @redverk_names.map { |name| RedverkTag.find_or_create_named(name).id }.uniq
          added = after - before
          removed = before - after
          RedverkTagging.insert_all(added.map { |tag_id| { issue_id: id, tag_id: tag_id } }) if added.any?
          if removed.any?
            RedverkTagging.where(issue_id: id, tag_id: removed).delete_all
            RedverkTag.prune(removed)
          end
          redverk_taggings.reset
          redverk_tags.reset
        end
        @redverk_names = nil
      end

      def remember_redverk_tags
        @redverk_removed_ids = RedverkTagging.where(issue_id: id).pluck(:tag_id)
      end

      def prune_redverk_tags
        RedverkTag.prune(@redverk_removed_ids) if @redverk_removed_ids.present?
      end
    end
  end
end
