# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class IssueTagsTest < ActiveSupport::TestCase
  include RedverkTagsTestHelper

  def setup
    User.current = User.find(2)
  end

  def test_create_with_tags
    issue = Issue.generate!(tag_names: 'zeta, Alpha')
    assert_equal %w[Alpha zeta], issue.tag_names
    assert_equal %w[Alpha zeta], Issue.find(issue.id).redverk_tags.map(&:name)
  end

  def test_nothing_is_written_when_the_issue_is_invalid
    issue = Issue.find(1)
    issue.subject = ''
    issue.tag_names = 'x'
    assert_not issue.save
    assert_equal ['x'], issue.tag_names
    assert_equal 0, RedverkTag.count
    assert_equal [], issue.reload.tag_names
  end

  def test_keeps_the_existing_spelling
    tag_issue(1, 'API')
    assert_equal ['API'], tag_issue(2, 'api').tag_names
  end

  def test_change_is_in_the_history_and_updates_the_issue
    tag_issue(1, 'a')
    Issue.where(id: 1).update_all(updated_on: 1.day.ago)
    issue = Issue.find(1)
    updated = issue.updated_on
    issue.init_journal(User.find(2))
    issue.tag_names = 'a, b'
    assert_difference('Journal.count') { assert issue.save }
    detail = issue.journals.order(:id).last.details.first
    assert_equal ['redverk_tag_list', 'a', 'a, b'], [detail.prop_key, detail.old_value, detail.value]
    assert_operator issue.reload.updated_on, :>, updated
  end

  def test_the_same_tags_give_no_history
    tag_issue(1, 'b', 'a')
    issue = Issue.find(1)
    issue.init_journal(User.find(2))
    issue.tag_names = 'A, b'
    assert_no_difference('Journal.count') { assert issue.save }
  end

  def test_add_and_remove_leave_other_tags
    tag_issue(1, 'a', 'b')
    issue = Issue.find(1)
    issue.add_tag_names = 'c'
    issue.remove_tag_names = 'B'
    issue.save!
    assert_equal %w[a c], issue.reload.tag_names
  end

  def test_copy_and_move_keep_tags
    tag_issue(1, 'a')
    copy = Issue.find(1).copy
    assert copy.save
    assert_equal ['a'], copy.reload.tag_names
    issue = Issue.find(1)
    issue.project_id = 2
    issue.save!
    assert_equal ['a'], issue.reload.tag_names
  end

  def test_project_copy_keeps_tags
    tag_issue(1, 'a')
    project = Project.new(name: 'Copy', identifier: 'copy')
    assert project.copy(Project.find(1), only: ['issues'])
    assert_equal ['a'], project.issues.find_by(subject: Issue.find(1).subject).tag_names
  end

  def test_deleting_an_issue_cleans_up
    issue = Issue.generate!(tag_names: 'gone')
    issue.destroy
    assert_equal [0, 0], [RedverkTag.count, RedverkTagging.count]
  end

  def test_too_long_name
    issue = Issue.find(1)
    issue.tag_names = 'x' * 61
    assert_not issue.save
    assert_match(/60 characters/, issue.errors.full_messages.join)
  end

  def test_only_admins_create
    tag_issue(1, 'known')
    tag_issue(6, 'secret')
    with_tag_settings('only_admins_create' => '1') do
      User.current = User.find(3)
      issue = Issue.find(2)
      issue.tag_names = 'known'
      assert issue.save
      # A hidden tag gives the same answer as one that doesn't exist.
      RedverkTag.visible.where(name: 'secret').exists? && flunk('fixture changed: user 3 can see issue 6')
      %w[new secret].each do |name|
        issue.tag_names = "known, #{name}"
        assert_not issue.save
        assert_match(/There is no tag “#{name}”/, issue.errors.full_messages.join)
      end
      User.current = User.find(1)
      issue.tag_names = 'known, new'
      assert issue.save
    end
  end

  def test_safe_attributes_need_edit_permission
    issue = Issue.find(1)
    assert issue.safe_attribute?('tag_names', User.find(2))
    assert_not issue.safe_attribute?('tag_names', User.anonymous)
  end
end
