# frozen_string_literal: true

class Retort::RetortsController < ApplicationController
  requires_plugin Retort::PLUGIN_NAME

  before_action :ensure_logged_in
  before_action :load_post

  def show
    render json: { retorts: Retort::Reactions.for_posts([@post.id]).fetch(@post.id, []) }
  end

  def update
    emoji = params[:retort]
    unless Retort::Reactions.valid_emoji?(emoji)
      return render_json_error(I18n.t("retort.invalid_emoji"), status: 422)
    end

    Retort::Reactions.toggle!(@post, current_user, emoji)
    # Only announce the change. Each reader must be authorized to fetch the usernames.
    @post.publish_change_to_clients!(:retorts_changed, skip_topic_stats: true)
    show
  end

  private

  def load_post
    @post = Post.find(params[:post_id])
    raise Discourse::InvalidAccess unless Retort::Reactions.available?(@post, guardian)
  end
end
