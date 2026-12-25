# frozen_string_literal: true

module Retort
  class Reactions
    def self.available?(post, guardian)
      return false unless SiteSetting.enable_emoji
      return false unless guardian.authenticated? && !guardian.user.silenced?
      return false if post.trashed? || post.hidden? || !post.topic || post.topic.archived?
      return false unless guardian.can_see?(post) && guardian.can_create?(Post, post.topic)

      category = post.topic.category&.name
      return true if category.blank?

      SiteSetting.retort_disabled_categories.split("|").none? { |name| name.strip.casecmp?(category) }
    end

    def self.valid_emoji?(name)
      return false unless name.is_a?(String) && name.match?(/\A[^\s:|\x00]{1,100}(?::t[1-6])?\z/)
      if SiteSetting.retort_limited_emoji_set
        return false unless SiteSetting.retort_allowed_emojis.split("|").map(&:strip).include?(name)
      end

      emoji = Emoji[name]
      emoji.present? && !Emoji.denied&.include?(emoji.name)
    end

    # Retort 1.x stored a JSON array of usernames under "<emoji>|retort".
    def self.for_posts(ids)
      details = PostDetail.where(post_id: ids, extra: PLUGIN_NAME).order(:id)
      details.each_with_object({}) do |detail, result|
        names = usernames(detail)
        next if names.empty?

        (result[detail.post_id] ||= []) << {
          post_id: detail.post_id,
          emoji: detail.key.delete_suffix("|retort"),
          usernames: names,
        }
      end
    end

    def self.toggle!(post, user, emoji)
      # Lock the post, including when this is the first reaction and no detail exists yet.
      post.with_lock do
        details = PostDetail.where(post_id: post.id, extra: PLUGIN_NAME)
        target = details.find_or_initialize_by(key: "#{emoji}|retort")
        names = usernames(target)

        if names.include?(user.username)
          remove!(target, names, user.username)
        else
          rate_limit!(user)
          unless SiteSetting.retort_allow_multiple_reactions
            details.each { |detail| remove!(detail, usernames(detail), user.username) }
          end
          target.update!(value: (names + [user.username]).to_json)
        end
      end
    end

    def self.usernames(detail)
      return [] if detail.value.blank?
      JSON.parse(detail.value)
    end

    def self.remove!(detail, names, username)
      return unless names.delete(username)
      names.empty? ? detail.destroy! : detail.update!(value: names.to_json)
    end

    def self.rate_limit!(user)
      multiplier =
        case user.trust_level
        when 2
          SiteSetting.retort_tl2_max_per_day_multiplier
        when 3
          SiteSetting.retort_tl3_max_per_day_multiplier
        when 4
          SiteSetting.retort_tl4_max_per_day_multiplier
        else
          1
        end
      limit = (SiteSetting.retort_max_per_day * multiplier).to_i
      RateLimiter.new(user, "create_retort", limit, 1.day.to_i).performed!
    end

    private_class_method :usernames, :remove!, :rate_limit!
  end
end
