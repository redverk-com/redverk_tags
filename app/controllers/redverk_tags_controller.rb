# frozen_string_literal: true

class RedverkTagsController < ApplicationController
  layout 'admin', except: %i[suggest update_issue]
  self.main_menu = false

  before_action :require_admin, except: %i[suggest update_issue]
  before_action :find_tag, only: %i[edit update destroy]
  before_action :find_issue, only: :update_issue
  accept_api_auth :suggest, :update_issue

  SUGGESTIONS = 12

  def index
    @tags = RedverkTag.sorted.to_a
    @counts = RedverkTagging.group(:tag_id).count
    @tag ||= RedverkTag.new
  end

  def create
    @tag = RedverkTag.new(name: params.dig(:redverk_tag, :name).to_s, pinned: true)
    if @tag.save
      flash[:notice] = l(:notice_successful_create)
      redirect_to redverk_tags_path
    else
      index
      render :index
    end
  end

  def edit; end

  def update
    attributes = params.require(:redverk_tag).permit(:name, :color, :pinned)
    name = attributes.delete(:name)
    kept = nil
    RedverkTag.transaction do
      raise ActiveRecord::Rollback unless @tag.update(attributes)

      kept = name.nil? ? @tag : @tag.rename(name)
      raise ActiveRecord::Rollback unless kept
    end
    return render(:edit) unless kept

    RedverkTag.prune([kept.id])
    flash[:notice] = l(:notice_successful_update)
    redirect_to redverk_tags_path
  end

  def destroy
    @tag.destroy
    flash[:notice] = l(:notice_successful_delete)
    redirect_to redverk_tags_path
  end

  # Merges or deletes the selected tags.
  def bulk
    tags = RedverkTag.where(id: params[:ids]).to_a
    if tags.empty?
      flash[:error] = l(:error_redverk_tags_none_selected)
    elsif params[:delete]
      RedverkTag.transaction { tags.each(&:destroy!) }
      flash[:notice] = l(:notice_successful_delete)
    else
      merge(tags, params[:into].to_s)
    end
    redirect_to redverk_tags_path
  end

  # Tags for the picker: the project's own first, then the most used.
  def suggest
    query = RedverkTag.key(params[:q])
    pattern = "%#{RedverkTag.sanitize_sql_like(query)}%"
    # With an exact match this can't miss it, however many tags there are.
    tags = RedverkTag.visible.where('name_key LIKE ?', pattern).order(Arel.sql('LENGTH(name_key)')).limit(500).to_a
    used = RedverkTagging.visible.where(tag_id: tags.map(&:id))
    counts = used.group(:tag_id).count
    here = {}
    if params[:project_id].present?
      here = used.joins(:issue).where(issues: { project_id: params[:project_id].to_i }).group(:tag_id).count
    end
    tags = tags.sort_by do |t|
      [t.name_key.start_with?(query) ? 0 : 1, -here.fetch(t.id, 0), -counts.fetch(t.id, 0), t.name_key]
    end
    render json: tags.first(SUGGESTIONS).map { |t| { name: t.name, color: t.color, count: counts.fetch(t.id, 0) } }
  end

  # Adds and removes tags on one issue. It takes changes, not the whole list, so two
  # people can tag the same issue at the same time.
  def update_issue
    return deny_access unless @issue.attributes_editable?

    # Tagging is housekeeping: it's in the history, but doesn't send email.
    @issue.init_journal(User.current).notify = false
    version = @issue.lock_version
    @issue.add_tag_names = params[:add] if params[:add].present?
    @issue.remove_tag_names = params[:remove] if params[:remove].present?
    if @issue.save
      render json: { tags: @issue.redverk_tags.map { |t| { name: t.name, color: t.color } },
                     lock_version_was: version, lock_version: @issue.lock_version,
                     html: helpers.redverk_tag_links(@issue.redverk_tags, @issue.project) }
    else
      render json: { errors: @issue.errors.full_messages }, status: 422
    end
  rescue ActiveRecord::StaleObjectError
    render json: { errors: [l(:notice_issue_update_conflict)] }, status: :conflict
  end

  private

  def find_tag
    @tag = RedverkTag.find(params[:id])
  rescue ActiveRecord::RecordNotFound
    render_404
  end

  def merge(tags, name)
    target = RedverkTag.named(name) || RedverkTag.create(name: name)
    if target.persisted?
      RedverkTag.merge_into(target, tags)
      flash[:notice] = l(:notice_redverk_tags_merged, name: target.name)
    else
      flash[:error] = target.errors.full_messages.to_sentence
    end
  end
end
