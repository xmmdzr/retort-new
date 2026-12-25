import { ajax } from "discourse/lib/ajax";
import { apiInitializer } from "discourse/lib/api";
import RetortMenu from "../components/retort-menu.gjs";

export default apiInitializer((api) => {
  const settings = api.container.lookup("service:site-settings");
  if (!settings.retort_enabled || !settings.enable_emoji) {
    return;
  }

  api.addTrackedPostProperties("retorts");
  api.registerValueTransformer(
    "post-menu-buttons",
    ({ value: buttons, context: { buttonKeys } }) => {
      buttons.add("retort", RetortMenu, { before: buttonKeys.REPLIES });
    }
  );

  const pending = new WeakMap();
  api.registerCustomPostMessageCallback(
    "retorts_changed",
    async (controller, { id, post_number }) => {
      const post = controller.shouldRenderNestedView
        ? controller.nestedController?.postRegistry.get(post_number)
        : controller.model?.postStream?.findLoadedPost(id);

      if (post?.id !== id || !post.retorts) {
        return;
      }

      // Ignore slow responses for a post that has since changed again.
      const previous = post.retorts;
      const request = ajax(`/retorts/${id}.json`);
      pending.set(post, request);
      try {
        const { retorts } = await request;
        if (pending.get(post) === request && post.retorts === previous) {
          post.retorts = retorts;
        }
      } catch {
        // The post may have become inaccessible since the topic was opened.
      } finally {
        if (pending.get(post) === request) {
          pending.delete(post);
        }
      }
    }
  );
});
