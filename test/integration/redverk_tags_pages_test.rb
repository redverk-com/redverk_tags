# frozen_string_literal: true

require File.expand_path('../test_helper', __dir__)

# The plugin's parts inside Redmine's own pages.
class RedverkTagsPagesTest < Redmine::IntegrationTest
  include RedverkTagsTestHelper

  def setup
    User.current = User.find(1)
    tag_issue(1, 'one', '<script>')
    User.current = nil
  end

  def test_issue_page
    get '/issues/1'
    assert_response :success
    assert_select '.redverk-tags a.redverk-tag', 2
    assert_select '.redverk-tags-inline', 0
    log_user('jsmith', 'jsmith')
    get '/issues/1'
    assert_select '.redverk-tags-inline[data-update-url="/issues/1/redverk_tags"]'
    assert_select 'input[name=?][value=?]', 'issue[tag_names]', '<script>, one'
  end

  def test_create_and_edit_through_the_forms
    log_user('jsmith', 'jsmith')
    get '/projects/ecookbook/issues/new', params: { issue: { tag_names: 'preset' } }
    assert_select 'input[name=?][value=?]', 'issue[tag_names]', 'preset'
    post '/projects/ecookbook/issues', params: { issue: { tracker_id: 1, subject: 'New', priority_id: 5, tag_names: 'x, y' } }
    assert_response :redirect, css_select('#errorExplanation').to_s
    issue = Issue.order(:id).last
    assert_equal %w[x y], issue.tag_names
    put "/issues/#{issue.id}", params: { issue: { tag_names: '' } }
    assert_equal [], issue.reload.tag_names
    follow_redirect!
    assert_select '#history ul li', text: /Tags deleted \(x, y\)/
  end

  def test_list_with_column_filter_sidebar_and_export
    params = { set_filter: 1, f: ['redverk_tags'], op: { redverk_tags: '=' }, v: { redverk_tags: ['one'] },
               c: %w[id subject redverk_tags] }
    get '/projects/ecookbook/issues', params: params
    assert_response :success
    assert_select 'table.issues tbody tr.issue', 1
    assert_select 'td.redverk_tags a.redverk-tag', 2
    assert_select '#sidebar ul.redverk-tags-sidebar li', 2
    get '/projects/ecookbook/issues.csv', params: params
    assert_response :success
    assert_includes response.body, '"<script>, one"'
    get '/projects/ecookbook/issues.pdf', params: params
    assert_response :success
  end

  def test_link_on_a_tag_finds_the_issue
    get '/projects/ecookbook/issues'
    link = css_select('#sidebar a.redverk-tag').detect { |a| a.text == '<script>' }
    get link['href']
    assert_response :success
    assert_select 'tr#issue-1'
    assert_select 'table.issues tbody tr.issue', 1
  end

  def test_bulk_edit_and_context_menu
    log_user('jsmith', 'jsmith')
    get '/issues/bulk_edit', params: { ids: [1, 2] }
    assert_response :success
    assert_select 'input[name=?]', 'issue[add_tag_names]'
    post '/issues/bulk_update', params: { ids: [1, 2], issue: { add_tag_names: 'both', remove_tag_names: 'one' } }
    assert_response :redirect
    assert_equal ['<script>', 'both'], Issue.find(1).tag_names
    assert_equal ['both'], Issue.find(2).tag_names
    [[1], [1, 2]].each do |ids|
      get '/issues/context_menu', params: { ids: ids }
      assert_response :success
      assert_select 'a.icon-checked[data-method=post]', text: 'both'
      assert_includes CGI.unescape(response.body), 'issue[remove_tag_names]=both'
    end
  end

  def test_rest_api
    get '/issues/1.json', params: { include: 'tags' }
    assert_equal ['<script>', 'one'], JSON.parse(response.body)['issue']['tags']
    get '/issues/1.json'
    assert_not JSON.parse(response.body)['issue'].key?('tags')
    get '/issues.xml', params: { include: 'tags' }
    assert_equal ['<script>', 'one'], Nokogiri::XML(response.body).xpath('/issues/issue[id=1]/tags/tag').map(&:text)
    get '/issues.json', params: { include: 'tags' }
    assert_equal [[], ['<script>', 'one']], JSON.parse(response.body)['issues'].map { |i| i['tags'] }.uniq.sort
    with_settings rest_api_enabled: '1' do
      put '/issues/1.json', params: { issue: { tag_names: %w[p q] } }.to_json,
                            headers: credentials('jsmith').merge('CONTENT_TYPE' => 'application/json')
      assert_response :no_content
    end
    assert_equal %w[p q], Issue.find(1).tag_names
  end

  def test_settings
    log_user('admin', 'admin')
    get '/settings/plugin/redverk_tags'
    assert_response :success
    get '/admin'
    assert_select 'a.redverk-tags', text: /Tags/
    post '/settings/plugin/redverk_tags', params: { settings: { only_admins_create: '1', sidebar: '0' } }
    get '/projects/ecookbook/issues'
    assert_select 'ul.redverk-tags-sidebar', 0
  end
end
