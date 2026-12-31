# frozen_string_literal: true

require File.expand_path('../../../test/test_helper', __dir__)

module RedverkTagsTestHelper
  def self.included(base)
    base.fixtures :projects, :users, :email_addresses, :user_preferences, :roles, :members, :member_roles, :issues,
                  :issue_statuses, :issue_relations, :issue_categories, :trackers, :projects_trackers, :enabled_modules,
                  :enumerations, :workflows, :versions, :journals, :journal_details, :watchers, :queries, :attachments,
                  :custom_fields, :custom_values, :custom_fields_trackers, :custom_fields_projects
  end

  def with_tag_settings(values)
    before = Setting.plugin_redverk_tags
    Setting.plugin_redverk_tags = before.to_h.merge(values)
    yield
  ensure
    Setting.plugin_redverk_tags = before
  end

  # Settings are cached outside the database, so a rollback doesn't reset them.
  def teardown
    super
    Setting.clear_cache
  end

  # Tags an issue without history.
  def tag_issue(id, *names)
    issue = Issue.find(id)
    issue.tag_names = names
    issue.save!(validate: false)
    issue
  end
end
