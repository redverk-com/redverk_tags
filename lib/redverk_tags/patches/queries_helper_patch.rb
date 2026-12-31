# frozen_string_literal: true

module RedverkTags
  module Patches
    module QueriesHelperPatch
      def column_content(column, item)
        return super unless column.name == :redverk_tags && item.is_a?(Issue)

        redverk_tag_links(item.redverk_tags, @project)
      end
    end
  end
end
