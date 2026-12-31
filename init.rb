# frozen_string_literal: true

# Redmine runs this file again on every code reload in development, so
# everything here can be repeated safely.

Redmine::Plugin.register :redverk_tags do
  name 'Redverk Tags'
  author 'Redverk'
  description 'Fast, colored tags for issues: type to add, click to filter.'
  version '1.0.0'
  url 'https://redverk.com/tags/'
  author_url 'https://redverk.com/'
  requires_redmine version_or_higher: '5.1.0'

  settings partial: 'settings/redverk_tags',
           default: { 'only_admins_create' => '0', 'sidebar' => '1' }

  menu :admin_menu, :redverk_tags, { controller: 'redverk_tags', action: 'index' },
       caption: :label_redverk_tags, icon: 'tag', plugin: :redverk_tags,
       html: { class: 'icon icon-redverk-tag' }
end

RedverkTags.setup
