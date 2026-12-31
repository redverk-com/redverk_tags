# frozen_string_literal: true

module RedverkTagsHelper
  def redverk_tag_chip(tag, project = nil)
    link_to tag.name, redverk_tag_path_for(tag, project),
            class: "redverk-tag redverk-tag-c#{tag.color}", title: l(:label_redverk_tag_open_issues, name: tag.name)
  end

  def redverk_tag_links(tags, project = nil)
    safe_join(tags.map { |tag| redverk_tag_chip(tag, project) }, ' ')
  end

  # Open issues with the tag, in the project or everywhere.
  def redverk_tag_path_for(tag, project = nil)
    _project_issues_path(project, set_filter: 1, f: %w[status_id redverk_tags],
                                  op: { status_id: 'o', redverk_tags: '=' }, v: { redverk_tags: [tag.name] })
  end

  # A text field that redverk_tags.js turns into a tag picker. Without JavaScript
  # it's a plain field for comma-separated names.
  def redverk_tags_field(name, value, project: nil, create: RedverkTag.user_can_create?, id: name.parameterize(separator: '_'))
    text_field_tag name, Array(value).join(', '),
                   id: id, size: 60, autocomplete: 'off', data: redverk_tags_data(project, create)
  end

  # No .json in the address: Redmine ignores the browser's login for those.
  def redverk_tags_data(project, create = RedverkTag.user_can_create?)
    { redverk_tags: true, url: suggest_redverk_tags_path(project_id: project&.id), create: create,
      text_create: l(:label_redverk_tag_create), text_remove: l(:label_redverk_tag_remove),
      text_none: l(:label_redverk_tag_no_match), placeholder: l(:label_redverk_tag_placeholder) }
  end

  # The most used tags on open issues, as [tag, count].
  def redverk_tags_in_use(project, limit = 20)
    issues = Issue.visible.open
    issues = issues.where(project.project_condition(Setting.display_subprojects_issues?)) if project
    counts = RedverkTagging.where(issue_id: issues.select(:id)).group(:tag_id).count
    top = counts.sort_by { |id, count| [-count, id] }.first(limit).to_h
    RedverkTag.where(id: top.keys).sorted.map { |tag| [tag, top[tag.id]] }
  end

  def redverk_icon(name, label)
    respond_to?(:sprite_icon) ? sprite_icon(name, label) : label
  end
end
