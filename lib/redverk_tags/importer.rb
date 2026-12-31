# frozen_string_literal: true

module RedverkTags
  # Copies tags from another plugin's tables, straight to ours: no history, no emails.
  class Importer
    Error = Class.new(StandardError)

    def initialize(tags_table, taggings_table)
      @tags_table = tags_table
      @taggings_table = taggings_table
      @db = RedverkTag.connection
    end

    def call
      require_columns(@tags_table, %w[id name])
      require_columns(@taggings_table, %w[tag_id taggable_id taggable_type])
      skipped = []
      issues = {}
      used = 0
      RedverkTag.transaction do
        rows.group_by { |name, _| RedverkTag.key(name) }.each_value do |group|
          name = group.first.first
          ids = group.map(&:last).uniq
          if RedverkTag.clean(name).empty? || RedverkTag.clean(name).length > RedverkTag::MAX_LENGTH
            skipped << name.to_s.truncate(40)
            next
          end
          tag = RedverkTag.find_or_create_named(name)
          used += 1
          ids -= RedverkTagging.where(tag_id: tag.id).pluck(:issue_id)
          ids.each_slice(1000) { |s| RedverkTagging.insert_all(s.map { |id| { issue_id: id, tag_id: tag.id } }) }
          group.each { |_, id| issues[id] = true }
        end
      end
      { tags: used, issues: issues.size, skipped: skipped }
    end

    private

    def rows
      tags = @db.quote_table_name(@tags_table)
      taggings = @db.quote_table_name(@taggings_table)
      @db.select_rows("SELECT t.name, i.id FROM #{taggings} tg INNER JOIN #{tags} t ON t.id = tg.tag_id " \
                      "INNER JOIN #{Issue.table_name} i ON i.id = tg.taggable_id " \
                      "WHERE tg.taggable_type = 'Issue' ORDER BY t.id, i.id")
    end

    def require_columns(table, names)
      raise Error, "There is no table “#{table}”. Set TAGS and TAGGINGS to the old plugin's tables." unless @db.table_exists?(table)

      missing = names - @db.columns(table).map(&:name)
      raise Error, "The table “#{table}” has no column #{missing.join(', ')}, so it can't be imported." if missing.any?
    end
  end
end
