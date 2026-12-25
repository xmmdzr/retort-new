# frozen_string_literal: true

describe Retort::RetortsController do
  fab!(:user)
  fab!(:other_user, :user)
  fab!(:category)
  fab!(:topic) { Fabricate(:topic, category: category) }
  fab!(:post_record) { Fabricate(:post, topic: topic) }

  let(:path) { "/retorts/#{post_record.id}.json" }

  before { SiteSetting.retort_enabled = true }

  def react(emoji)
    post path, params: { retort: emoji }
  end

  it "requires login and omits the field for anonymous readers" do
    react("wave")
    expect(response.status).to eq(403)
    get "/posts/#{post_record.id}.json"
    expect(response.status).to eq(200)
    expect(response.parsed_body).not_to have_key("retorts")
  end

  context "when signed in" do
    before { sign_in(user) }

    it "reads existing Retort 1.x data, adds and removes just the current user" do
      detail =
        PostDetail.create!(
          post: post_record,
          key: "wave|retort",
          extra: "retort",
          value: [other_user.username].to_json,
        )
      get "/t/#{topic.id}.json"
      expect(response.status).to eq(200)
      first_post = response.parsed_body.dig("post_stream", "posts", 0)
      expect(first_post["retorts"].first["usernames"]).to eq([other_user.username])

      react("wave")
      expect(response.status).to eq(200)
      expect(response.parsed_body.dig("retorts", 0, "usernames")).to eq(
        [other_user.username, user.username],
      )
      react("wave")
      expect(JSON.parse(detail.reload.value)).to eq([other_user.username])
    end

    it "persists a new reaction, returns it for other clients and removes the last vote" do
      react("heart")
      expect(response.status).to eq(200)
      get path
      expect(response.parsed_body["retorts"]).to eq(
        [{ "post_id" => post_record.id, "emoji" => "heart", "usernames" => [user.username] }],
      )
      react("heart")
      expect(response.parsed_body["retorts"]).to be_empty
      expect(PostDetail.exists?(post: post_record, extra: "retort")).to be(false)
    end

    it "supports multiple reactions and switches to a single reaction when configured" do
      react("heart")
      react("wave")
      expect(response.parsed_body["retorts"].pluck("emoji")).to eq(%w[heart wave])
      SiteSetting.retort_allow_multiple_reactions = false
      react("rocket")
      expect(response.parsed_body["retorts"].pluck("emoji")).to eq(["rocket"])
    end

    it "enforces the allowlist, rejects malformed input and respects denied emojis" do
      SiteSetting.retort_limited_emoji_set = true
      SiteSetting.retort_allowed_emojis = "wave|heart"
      react("wave")
      expect(response.status).to eq(200)
      react("rocket")
      expect(response.status).to eq(422)
      SiteSetting.retort_limited_emoji_set = false
      SiteSetting.emoji_deny_list = "heart"
      ["heart", "not_an_actual_retort_emoji", "wave|retort", ["wave"], ""].each do |invalid|
        react(invalid)
        expect(response.status).to eq(422)
      end
    end

    it "blocks both reads and writes for private posts the user cannot see" do
      private_topic = Fabricate(:private_message_topic, user: other_user, recipient: Fabricate(:user))
      private_post = Fabricate(:post, topic: private_topic, user: other_user)
      private_path = "/retorts/#{private_post.id}.json"
      get private_path
      expect(response.status).to eq(403)
      post private_path, params: { retort: "heart" }
      expect(response.status).to eq(403)
      expect(PostDetail.exists?(post: private_post, extra: "retort")).to be(false)
    end

    it "respects disabled categories regardless of case" do
      SiteSetting.retort_disabled_categories = "Other|#{category.name.upcase}"
      react("heart")
      expect(response.status).to eq(403)
      get "/posts/#{post_record.id}.json"
      expect(response.parsed_body).not_to have_key("retorts")
    end

    it "disallows reactions on archived topics" do
      topic.update!(archived: true)
      react("wave")
      expect(response.status).to eq(403)
    end

    it "disables the API and post field when the plugin is off" do
      SiteSetting.retort_enabled = false
      react("heart")
      expect(response.status).to eq(404)
      get "/posts/#{post_record.id}.json"
      expect(response.status).to eq(200)
      expect(response.parsed_body).not_to have_key("retorts")
    end

    it "does not let a silenced user react" do
      user.update!(silenced_till: 1.day.from_now)
      react("heart")
      expect(response.status).to eq(403)
    end

    it "rejects missing posts" do
      post "/retorts/0.json", params: { retort: "wave" }
      expect(response.status).to eq(404)
    end
  end
end
