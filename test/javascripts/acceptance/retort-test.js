import { click, visit } from "@ember/test-helpers";
import { test } from "qunit";
import { cloneJSON } from "discourse/lib/object";
import topicFixtures from "discourse/tests/fixtures/topic";
import { parsePostData } from "discourse/tests/helpers/create-pretender";
import {
  acceptance,
  loggedInUser,
  publishToMessageBus,
} from "discourse/tests/helpers/qunit-helpers";

const topicUrl = "/t/internationalization-localization/280";
const trigger = "#post_1 .post-controls button.retort";
const reaction = "#post_1 button.post-retort";

function setupTopic(needs) {
  needs.pretender((server, helper) => {
    const topic = cloneJSON(topicFixtures["/t/280/1.json"]);
    topic.details.can_create_post = true;
    topic.post_stream.posts[0].retorts = [];
    topic.post_stream.posts[1].retorts = [{ emoji: "wave", usernames: ["A"] }];
    server.get("/t/280.json", () => helper.response(topic));

    let retorts = [];
    server.post("/retorts/398.json", (request) => {
      const { retort } = parsePostData(request.requestBody);
      retorts = retorts.length
        ? []
        : [{ emoji: retort, usernames: [loggedInUser().username] }];
      return helper.response({ retorts });
    });
    server.get("/retorts/398.json", () =>
      helper.response({ retorts: [{ emoji: "wave", usernames: ["A", "B"] }] })
    );
  });
}

acceptance("Retort | post menu", function (needs) {
  needs.user();
  needs.settings({ retort_enabled: true, retort_limited_emoji_set: false });
  setupTopic(needs);

  test("opens the core picker, reacts, and toggles off", async function (assert) {
    await visit(topicUrl);
    assert.dom(trigger).exists();
    assert.dom("#post_2 button.retort").exists();
    assert.dom("#post_3 button.retort").doesNotExist();
    await click(trigger);
    await click(".emoji-picker__section-emojis img.emoji");
    assert.dom(".emoji-picker").doesNotExist();
    assert.dom(reaction).hasAttribute("aria-pressed", "true");
    assert.dom(`${reaction} .post-retort__count`).hasText("1");
    await click(reaction);
    assert.dom(reaction).doesNotExist();
    assert.dom("#post_2 .post-retort__count").hasText("1");
  });

  test("refreshes only a loaded post after a topic message", async function (assert) {
    await visit(topicUrl);
    await publishToMessageBus("/topic/280", {
      id: 398,
      post_number: 1,
      type: "retorts_changed",
    });
    assert.dom(reaction).hasAttribute("aria-pressed", "false");
    assert.dom(`${reaction} .post-retort__count`).hasText("2");
  });
});

acceptance("Retort | mobile limited picker", function (needs) {
  needs.user();
  needs.mobileView();
  needs.settings({
    retort_enabled: true,
    retort_limited_emoji_set: true,
    retort_allowed_emojis: "heart|wave",
  });
  setupTopic(needs);

  test("offers the configured set", async function (assert) {
    await visit(topicUrl);
    await click(trigger);
    assert.dom(".retort-picker button").exists({ count: 2 });
    await click('.retort-picker button[title="heart"]');
    assert.dom(`${reaction} img`).hasAttribute("alt", "heart");
  });
});

acceptance("Retort | anonymous", function (needs) {
  needs.settings({ retort_enabled: true });
  setupTopic(needs);

  test("does not render a picker for guests", async function (assert) {
    await visit(topicUrl);
    assert.dom(trigger).doesNotExist();
  });
});
