# frozen_string_literal: true

Retort::Engine.routes.draw do
  get "/:post_id" => "retorts#show", :constraints => { post_id: /\d+/ }
  post "/:post_id" => "retorts#update", :constraints => { post_id: /\d+/ }
end

Discourse::Application.routes.draw { mount ::Retort::Engine, at: "/retorts" }
