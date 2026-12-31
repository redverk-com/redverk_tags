# frozen_string_literal: true

module RedverkTags
  module Patches
    # The "Tags" column, and two filters: any of the tags, and all of them.
    module IssueQueryPatch
      # An array, so that CSV and PDF exports list the names.
      class TagsColumn < ::QueryColumn
        def value_object(issue)
          issue.redverk_tags.to_a
        end
        alias value value_object
      end

      def self.prepended(base)
        return if base.available_columns.any? { |c| c.name == :redverk_tags }

        base.available_columns += [TagsColumn.new(:redverk_tags, caption: :label_redverk_tags)]
      end

      def initialize_available_filters
        super
        add_available_filter 'redverk_tags', type: :list_optional, name: l(:label_redverk_tags),
                                             values: -> { redverk_tag_values('redverk_tags') }
        add_available_filter 'redverk_tags_all', type: :list, name: l(:label_redverk_tags_all),
                                                 values: -> { redverk_tag_values('redverk_tags_all') }
      end

      # Loads the tags of all listed issues with one query.
      def issues(options = {})
        list = super
        if has_column?(:redverk_tags) && list.any?
          tags = RedverkTagging.where(issue_id: list.map(&:id)).includes(:tag).group_by(&:issue_id)
          list.each do |issue|
            found = (tags[issue.id] || []).filter_map(&:tag).sort_by(&:name_key)
            issue.association(:redverk_tags).target = found
          end
        end
        list
      end

      def sql_for_redverk_tags_field(_field, operator, value)
        case operator
        when '*', '!*' then redverk_tagged_sql(nil, operator == '!*')
        when '=', '!' then redverk_tagged_sql(redverk_tag_ids(value), operator == '!')
        else '1=0'
        end
      end

      def sql_for_redverk_tags_all_field(_field, operator, value)
        names = Array(value).map { |v| RedverkTag.key(v) }.uniq
        ids = redverk_tag_ids(value)
        all = if ids.size < names.size
                '1=0' # one of the tags doesn't exist, so no issue has them all
              else
                ids.map { |id| redverk_tagged_sql([id], false) }.join(' AND ')
              end
        operator == '!' ? "(NOT (#{all}))" : "(#{all})"
      end

      private

      def redverk_tag_ids(names)
        RedverkTag.where(name_key: Array(names).map { |v| RedverkTag.key(v) }).pluck(:id)
      end

      def redverk_tagged_sql(ids, negated)
        return negated ? '1=1' : '1=0' if ids && ids.empty?

        only = ids ? " AND rt.tag_id IN (#{ids.join(',')})" : ''
        "#{'NOT ' if negated}EXISTS (SELECT 1 FROM #{RedverkTagging.table_name} rt " \
          "WHERE rt.issue_id = #{Issue.table_name}.id#{only})"
      end

      # Includes the names in use by this query, even if no issue has them now.
      def redverk_tag_values(field)
        names = RedverkTag.visible.sorted.pluck(:name)
        names |= Array(values_for(field)).reject(&:blank?)
        names.map { |name| [name, name] }
      end
    end
  end
end
