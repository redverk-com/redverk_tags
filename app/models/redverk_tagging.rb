# frozen_string_literal: true

class RedverkTagging < ActiveRecord::Base
  belongs_to :issue
  belongs_to :tag, class_name: 'RedverkTag'

  # Taggings of issues that the user can see.
  scope :visible, ->(user = User.current) { where(issue_id: Issue.visible(user).select(:id)) }
end
