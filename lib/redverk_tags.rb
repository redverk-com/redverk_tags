# frozen_string_literal: true

module RedverkTags
  def self.setup
    prepend_once(Issue, Patches::IssuePatch)
    prepend_once(IssueQuery, Patches::IssueQueryPatch)
    prepend_once(IssuesController, Patches::IssuesControllerPatch)
    prepend_once(QueriesHelper, Patches::QueriesHelperPatch)
    ApplicationHelper.include(RedverkTagsHelper) unless ApplicationHelper.include?(RedverkTagsHelper)
    Hooks # loading it registers the view hooks
  end

  def self.prepend_once(target, mod)
    target.prepend(mod) unless target.ancestors.include?(mod)
  end
end
