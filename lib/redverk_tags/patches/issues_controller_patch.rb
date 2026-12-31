# frozen_string_literal: true

module RedverkTags
  module Patches
    # Adds tags to the REST API with include=tags. Redmine's API templates have no
    # hook, so this completes the finished response instead of replacing templates.
    module IssuesControllerPatch
      def self.prepended(base)
        base.after_action :add_redverk_tags_to_api, only: %i[show index]
      end

      private

      def add_redverk_tags_to_api
        return unless api_request? && response.successful? && include_in_api_response?('tags')

        ids = (action_name == 'show' ? [@issue] : Array(@issues)).compact.map(&:id)
        tags = ids.index_with { [] }
        RedverkTagging.where(issue_id: ids).includes(:tag).each do |tagging|
          tags[tagging.issue_id] << tagging.tag.name if tagging.tag
        end
        tags.each_value { |names| names.sort_by! { |n| RedverkTag.key(n) } }

        case request.format.symbol
        when :json then response.body = redverk_tags_json(response.body, tags)
        when :xml then response.body = redverk_tags_xml(response.body, tags)
        end
      end

      def redverk_tags_json(body, tags)
        # With JSONP the body isn't JSON; leave it as it is.
        json = JSON.parse(body)
        (json['issue'] ? [json['issue']] : json['issues']).each { |i| i['tags'] = tags.fetch(i['id'], []) }
        json.to_json
      rescue JSON::ParserError
        body
      end

      def redverk_tags_xml(body, tags)
        doc = Nokogiri::XML(body)
        doc.xpath('/issue | /issues/issue').each do |node|
          list = node.add_child(doc.create_element('tags', type: 'array'))
          tags.fetch(node.at_xpath('id').text.to_i, []).each { |n| list.add_child(doc.create_element('tag', n)) }
        end
        doc.to_xml
      end
    end
  end
end
