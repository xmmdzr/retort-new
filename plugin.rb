# frozen_string_literal: true

# name: retort
# about: Emoji reactions in the Discourse post menu
# version: 2.0.0
# authors: James Kiesel (gdpelican), Robert Barrow, xmmdzr
# url: https://github.com/xmmdzr/retort-new

enabled_site_setting :retort_enabled
register_asset "stylesheets/retort.scss"
register_svg_icon "far-face-smile"

module ::Retort
  PLUGIN_NAME = "retort"

  class Engine < ::Rails::Engine
    engine_name PLUGIN_NAME
    isolate_namespace Retort
  end
end

after_initialize do
  require_relative "lib/retort/reactions"
  require_relative "app/controllers/retort/retorts_controller"

  reloadable_patch do
    TopicView.on_preload do |view|
      next unless SiteSetting.retort_enabled && view.guardian.authenticated?
      next if view.posts.blank?

      view.set_preloaded_post_data(:retorts, Retort::Reactions.for_posts(view.posts.map(&:id)))
    end
  end

  add_to_serializer(
    :post,
    :retorts,
    include_condition: -> { Retort::Reactions.available?(object, scope) },
  ) do
    data = topic_view&.preloaded_post_data(:retorts) || Retort::Reactions.for_posts([object.id])
    data.fetch(object.id, [])
  end
end
