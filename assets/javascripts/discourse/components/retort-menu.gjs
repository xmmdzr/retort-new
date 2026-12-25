import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { fn } from "@ember/helper";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import EmojiPickerContent from "discourse/components/emoji-picker/content";
import DMenu from "discourse/float-kit/components/d-menu";
import { ajax } from "discourse/lib/ajax";
import { popupAjaxError } from "discourse/lib/ajax-error";
import { emojiUrlFor } from "discourse/lib/text";
import { i18n } from "discourse-i18n";

export default class RetortMenu extends Component {
  static extraControls = true;

  static shouldRender({ post, state }) {
    return Boolean(
      state.currentUser &&
      state.canCreatePost &&
      !post.deleted &&
      !post.hidden &&
      !post.topic?.archived &&
      Array.isArray(post.retorts)
    );
  }

  @service currentUser;
  @service siteSettings;

  @tracked saving = false;

  get allowedEmojis() {
    return this.siteSettings.retort_allowed_emojis
      .split("|")
      .map((name) => name.trim())
      .filter(Boolean);
  }

  get reactions() {
    return this.args.post.retorts.map(({ emoji, usernames }) => {
      const key =
        usernames.length === 1
          ? "one_person"
          : usernames.length === 2
            ? "two_people"
            : "many_people";
      return {
        emoji,
        count: usernames.length,
        selected: usernames.includes(this.currentUser.username),
        title: i18n(`retort.reactions.${key}`, {
          emoji,
          first: usernames[0],
          second: usernames[1],
          count: usernames.length - 2,
        }),
      };
    });
  }

  @action
  selectAllowed(emoji, close) {
    close();
    return this.toggle(emoji);
  }

  @action
  async toggle(emoji) {
    if (this.saving) {
      return;
    }
    this.saving = true;
    const post = this.args.post;
    try {
      const result = await ajax(`/retorts/${post.id}.json`, {
        type: "POST",
        data: { retort: emoji },
      });
      post.retorts = result.retorts;
    } catch (error) {
      popupAjaxError(error);
    } finally {
      this.saving = false;
    }
  }

  <template>
    <div class="post-retort-container">
      <DMenu
        @ariaLabel={{i18n "retort.title"}}
        @disabled={{this.saving}}
        @groupIdentifier="emoji-picker"
        @icon="far-face-smile"
        @identifier={{if
          this.siteSettings.retort_limited_emoji_set
          "retort-picker"
          "emoji-picker"
        }}
        @maxWidth={{405}}
        @modalForMobile={{true}}
        @title={{i18n "retort.title"}}
        @triggerClass="retort btn-flat"
      >
        <:content as |menu|>
          {{#if this.siteSettings.retort_limited_emoji_set}}
            <div class="retort-picker">
              {{#each this.allowedEmojis as |emoji|}}
                <button
                  class="btn btn-flat"
                  title={{emoji}}
                  type="button"
                  {{on "click" (fn this.selectAllowed emoji menu.close)}}
                >
                  <img alt={{emoji}} class="emoji" src={{emojiUrlFor emoji}} />
                </button>
              {{/each}}
            </div>
          {{else}}
            <EmojiPickerContent
              @close={{menu.close}}
              @context="topic"
              @didSelectEmoji={{this.toggle}}
            />
          {{/if}}
        </:content>
      </DMenu>

      {{#each this.reactions key="emoji" as |reaction|}}
        <button
          aria-label={{reaction.title}}
          aria-pressed={{if reaction.selected "true" "false"}}
          class="post-retort"
          disabled={{this.saving}}
          title={{reaction.title}}
          type="button"
          {{on "click" (fn this.toggle reaction.emoji)}}
        >
          <img
            alt={{reaction.emoji}}
            class="emoji"
            src={{emojiUrlFor reaction.emoji}}
          />
          <span class="post-retort__count">{{reaction.count}}</span>
        </button>
      {{/each}}
    </div>
  </template>
}
