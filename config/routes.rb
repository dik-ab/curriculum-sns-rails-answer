Rails.application.routes.draw do
  match "*path", to: "application#preflight", via: :options

  get "health" => "sns#health"
  get "up" => "rails/health#show", as: :rails_health_check

  post "auth/register" => "sns#register"
  get "auth/verify-email" => "sns#verify_email"
  post "auth/login" => "sns#login"
  post "auth/logout" => "sns#logout"
  get "auth/me" => "sns#me"

  post "posts" => "sns#create_post"
  get "posts" => "sns#posts"
  get "posts/timeline" => "sns#timeline"
  delete "posts/:id" => "sns#delete_post"
  post "posts/:id/likes" => "sns#like_post"
  delete "posts/:id/likes" => "sns#unlike_post"
  post "posts/:id/like" => "sns#like_post"
  delete "posts/:id/like" => "sns#unlike_post"

  patch "users/me" => "sns#update_me"
  post "users/me/avatar-upload-url" => "sns#create_avatar_upload_url"
  get "users/:username" => "sns#profile"
  get "users/:username/posts" => "sns#user_posts"
  post "users/:username/follow" => "sns#follow"
  delete "users/:username/follow" => "sns#unfollow"

  get "conversations" => "sns#conversations"
  post "conversations" => "sns#create_conversation"
  get "conversations/:id/messages" => "sns#messages"
  post "conversations/:id/messages" => "sns#create_message"

  put "uploads/avatars/:filename" => "sns#upload_avatar"
  get "uploads/avatars/:filename" => "sns#show_avatar"
end
