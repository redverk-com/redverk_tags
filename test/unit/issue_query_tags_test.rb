# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class IssueQueryTagsTest < ActiveSupport::TestCase
  include RedverkTagsTestHelper

  def setup
    User.current = User.find(1)
    tag_issue(1, 'a', 'b')
    tag_issue(2, 'b')
    tag_issue(3, 'c')
  end

  def ids(field, operator, *values)
    query = IssueQuery.new(name: '_', filters: {})
    query.add_filter(field, operator, values.presence || [''])
    assert query.valid?, query.errors.full_messages.join
    query.issue_ids
  end

  def test_any_of
    assert_equal [1, 2], ids('redverk_tags', '=', 'A', 'b').sort
    assert_equal [], ids('redverk_tags', '=', 'unknown')
  end

  def test_none_of
    found = ids('redverk_tags', '!', 'b')
    assert_equal [], found & [1, 2]
    assert_equal Issue.count - 2, found.size
    assert_equal Issue.count, ids('redverk_tags', '!', 'unknown').size
  end

  def test_with_and_without_tags
    assert_equal [1, 2, 3], ids('redverk_tags', '*').sort
    assert_equal Issue.count - 3, ids('redverk_tags', '!*').size
  end

  def test_all_of
    assert_equal [1], ids('redverk_tags_all', '=', 'a', 'b')
    assert_equal [], ids('redverk_tags_all', '=', 'a', 'unknown')
    assert_equal Issue.count - 1, ids('redverk_tags_all', '!', 'a', 'b').size
  end

  def test_values_are_quoted
    assert_equal [], ids('redverk_tags', '=', "x') OR 1=1 --")
  end

  def test_column_loads_all_tags_with_one_query
    query = IssueQuery.new(name: '_', filters: {}, column_names: %w[subject redverk_tags])
    queries = []
    subscriber = ActiveSupport::Notifications.subscribe('sql.active_record') { |*, p| queries << p[:sql] }
    list = query.issues
    assert_equal %w[a b], list.detect { |i| i.id == 1 }.redverk_tags.map(&:name)
    list.each { |i| i.redverk_tags.to_a }
    assert_equal 1, queries.grep(/redverk_taggings/).size
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def test_filter_values_include_names_no_longer_in_use
    query = IssueQuery.new(name: '_', filters: {})
    query.add_filter('redverk_tags', '=', ['gone'])
    assert_includes query.available_filters['redverk_tags'][:values].map(&:last), 'gone'
  end
end
