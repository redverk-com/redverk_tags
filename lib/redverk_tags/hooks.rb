# frozen_string_literal: true

module RedverkTags
  class Hooks < Redmine::Hook::ViewListener
    render_on :view_layouts_base_html_head, partial: 'redverk_tags/head'
    render_on :view_issues_show_details_bottom, partial: 'redverk_tags/issue'
    render_on :view_issues_form_details_bottom, partial: 'redverk_tags/form'
    render_on :view_issues_bulk_edit_details_bottom, partial: 'redverk_tags/bulk_edit'
    render_on :view_issues_context_menu_end, partial: 'redverk_tags/context_menu'
    render_on :view_issues_sidebar_queries_bottom, partial: 'redverk_tags/sidebar'
  end
end
