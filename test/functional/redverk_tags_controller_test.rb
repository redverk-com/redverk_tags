# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

class RedverkTagsControllerTest < Redmine::ControllerTest
  include RedverkTagsTestHelper

  def setup
    User.current = nil
    @request.session[:user_id] = 2
  end

  def json
    JSON.parse(response.body)
  end

  def test_administration_needs_an_administrator
    tag = RedverkTag.create!(name: 'a')
    get :index
    assert_response :forbidden
    get :edit, params: { id: tag.id }
    assert_response :forbidden
    patch :update, params: { id: tag.id, redverk_tag: { name: 'b' } }
    assert_response :forbidden
    delete :destroy, params: { id: tag.id }
    assert_response :forbidden
    post :bulk, params: { ids: [tag.id], delete: '1' }
    assert_response :forbidden
    assert_equal ['a'], RedverkTag.pluck(:name)
  end

  def test_index_and_edit
    @request.session[:user_id] = 1
    tag_issue(1, '<b>x</b>')
    get :index
    assert_response :success
    assert_select 'table.redverk-tags-admin a.redverk-tag', text: '<b>x</b>'
    get :edit, params: { id: RedverkTag.first.id }
    assert_response :success
    assert_select 'input[type=radio]', RedverkTag::COLORS
  end

  def test_create_pins_the_tag
    @request.session[:user_id] = 1
    post :create, params: { redverk_tag: { name: 'plan' } }
    assert_redirected_to '/redverk_tags'
    assert RedverkTag.named('plan').pinned?
    post :create, params: { redverk_tag: { name: 'PLAN' } }
    assert_response :success
    assert_select_error(/Name has already been taken/)
  end

  def test_update_and_merge_by_name
    @request.session[:user_id] = 1
    tag_issue(1, 'a')
    tag_issue(2, 'b')
    patch :update, params: { id: RedverkTag.named('a').id, redverk_tag: { name: 'a2', color: '5', pinned: '1' } }
    assert_equal ['a2', 5, true], RedverkTag.named('a2').attributes.values_at('name', 'color', 'pinned')
    patch :update, params: { id: RedverkTag.named('a2').id, redverk_tag: { name: 'b' } }
    assert_equal ['b'], RedverkTag.pluck(:name)
    patch :update, params: { id: RedverkTag.named('b').id, redverk_tag: { name: '', color: '3' } }
    assert_response :success
    assert_not_equal 3, RedverkTag.named('b').color if Zlib.crc32('b') % 12 != 3
  end

  def test_bulk_merge_and_delete
    @request.session[:user_id] = 1
    tag_issue(1, 'a')
    tag_issue(2, 'b')
    post :bulk, params: { ids: RedverkTag.pluck(:id), into: 'both', merge: '1' }
    assert_equal ['both'], RedverkTag.pluck(:name)
    assert_equal 2, RedverkTagging.count
    post :bulk, params: { ids: RedverkTag.pluck(:id), delete: '1' }
    assert_equal [0, 0], [RedverkTag.count, RedverkTagging.count]
  end

  def test_suggest_puts_the_project_first_and_hides_private_tags
    tag_issue(1, 'web-one')
    tag_issue(4, 'web-two') # project 2
    tag_issue(6, 'web-secret')
    @request.session[:user_id] = nil
    get :suggest, params: { q: 'WEB', project_id: 1 }
    assert_response :success
    assert_equal ['web-one'], json.map { |t| t['name'] }
    @request.session[:user_id] = 1
    get :suggest, params: { q: 'web', project_id: 5 }
    assert_equal 'web-secret', json.first['name']
    assert_equal 3, json.size
  end

  def test_suggest_treats_wildcards_as_text
    tag_issue(1, 'abc')
    get :suggest, params: { q: '%' }
    assert_equal [], json
  end

  def test_update_issue
    tag_issue(1, 'a', 'b')
    # Redmine only counts a new version if the time, in seconds, has changed.
    Issue.where(id: 1).update_all(updated_on: 1.day.ago)
    ActionMailer::Base.deliveries.clear
    assert_difference 'Journal.count' do
      patch :update_issue, params: { id: 1, add: ['<i>'], remove: ['a'] }
    end
    assert_response :success
    assert_equal ['<i>', 'b'], json['tags'].map { |t| t['name'] }
    assert_not_includes json['html'], '<i>'
    assert_equal json['lock_version'], Issue.find(1).lock_version
    assert_equal 1, json['lock_version'] - json['lock_version_was']
    assert_empty ActionMailer::Base.deliveries
  end

  def test_update_issue_needs_permission
    Role.all.each { |r| r.remove_permission!(:edit_issues, :edit_own_issues) }
    patch :update_issue, params: { id: 1, add: ['x'] }
    assert_response :forbidden
    @request.session[:user_id] = 4
    patch :update_issue, params: { id: 6, add: ['x'] }
    assert_response :forbidden
    assert_equal 0, RedverkTag.count
  end

  def test_update_issue_reports_errors
    patch :update_issue, params: { id: 1, add: ['x' * 70] }
    assert_response 422
    assert_match(/too long/, json['errors'].join)
  end
end
