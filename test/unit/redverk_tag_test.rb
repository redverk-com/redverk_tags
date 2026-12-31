# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class RedverkTagTest < ActiveSupport::TestCase
  include RedverkTagsTestHelper

  def setup
    User.current = User.find(1)
  end

  def test_parse_cleans_names_and_removes_duplicates
    assert_equal ['Back end', 'c#', 'ÅÄÖ'], RedverkTag.parse(" Back   end ,, c#,\tback end, ÅÄÖ, åäö")
    assert_equal %w[a b c], RedverkTag.parse(['a, b', 'c', nil])
    assert_equal [], RedverkTag.parse(nil)
  end

  def test_same_name_always_gets_the_same_color
    color = RedverkTag.create!(name: 'backend').color
    RedverkTag.delete_all
    assert_equal color, RedverkTag.create!(name: 'Backend').color
    assert_includes 0...RedverkTag::COLORS, color
  end

  def test_names_are_unique_whatever_the_case
    RedverkTag.create!(name: 'Backend')
    assert_not RedverkTag.new(name: 'BACKEND').valid?
    assert_equal 'Backend', RedverkTag.find_or_create_named('backEND').name
  end

  def test_visible_hides_tags_from_private_projects
    tag_issue(1, 'public')
    tag_issue(6, 'secret') # project 5 is private
    RedverkTag.create!(name: 'pinned', pinned: true)
    assert_equal %w[pinned public], RedverkTag.visible(User.anonymous).sorted.map(&:name)
    assert_equal %w[pinned public secret], RedverkTag.visible(User.find(1)).sorted.map(&:name)
  end

  def test_unused_tags_disappear_unless_pinned
    RedverkTag.create!(name: 'keep', pinned: true)
    tag_issue(1, 'keep', 'drop')
    tag_issue(1)
    assert_equal ['keep'], RedverkTag.pluck(:name)
  end

  def test_merge_moves_issues_without_duplicates
    tag_issue(1, 'bug', 'defect')
    tag_issue(2, 'defect')
    RedverkTag.merge_into(RedverkTag.named('bug'), [RedverkTag.named('defect'), RedverkTag.named('bug')])
    assert_nil RedverkTag.named('defect')
    assert_equal ['bug'], Issue.find(1).tag_names
    assert_equal ['bug'], Issue.find(2).tag_names
  end

  def test_rename_updates_saved_queries
    tag_issue(1, 'old')
    query = IssueQuery.new(name: 'q', user_id: 1)
    query.add_filter('redverk_tags', '=', %w[Old other])
    query.save!
    assert_equal 'new', RedverkTag.named('old').rename('new').name
    assert_equal %w[new other], query.reload.values_for('redverk_tags')
    assert_equal ['new'], Issue.find(1).tag_names
  end

  def test_rename_to_an_existing_name_merges
    tag_issue(1, 'one')
    tag_issue(2, 'two')
    assert_equal 'two', RedverkTag.named('one').rename('TWO').name
    assert_equal ['two'], Issue.find(1).tag_names
    assert_equal 1, RedverkTag.count
  end

  def test_rename_can_change_only_the_case
    tag_issue(1, 'api')
    assert RedverkTag.named('api').rename('API')
    assert_equal ['API'], Issue.find(1).tag_names
  end

  def test_rename_refuses_an_empty_name
    tag_issue(1, 'api')
    assert_nil RedverkTag.named('api').rename(' , ')
    assert_equal ['api'], Issue.find(1).tag_names
  end
end
