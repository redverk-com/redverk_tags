# frozen_string_literal: true

RedmineApp::Application.routes.draw do
  get 'redverk_tags/suggest', to: 'redverk_tags#suggest', as: 'suggest_redverk_tags'
  post 'redverk_tags/bulk', to: 'redverk_tags#bulk', as: 'bulk_redverk_tags'
  resources :redverk_tags, only: %i[index create edit update destroy]
  match 'issues/:id/redverk_tags', to: 'redverk_tags#update_issue', via: %i[patch put], as: 'issue_redverk_tags'
end
