class SnsController < ApplicationController
  def health
    render json: { status: "ok" }
  end

  def register
    user = User.create!(
      email: params.require(:email),
      username: params.require(:username),
      display_name: params.require(:displayName),
      password: params.require(:password)
    )
    token = EmailVerificationToken.create!(user:, token: SecureRandom.hex(32))

    render json: {
      message: "確認メールを送信しました",
      verificationUrl: "#{request.base_url}/auth/verify-email?token=#{token.token}"
    }, status: :created
  rescue ActiveRecord::RecordInvalid => e
    render json: { message: e.record.errors.full_messages.join("\n") }, status: :unprocessable_entity
  end

  def verify_email
    token = EmailVerificationToken.find_by!(token: params[:token])
    token.user.update!(email_verified_at: Time.current)
    token.destroy!

    render json: { message: "メールアドレスを確認しました" }
  end

  def login
    user = User.find_by(email: params.require(:email))
    unless user&.authenticate(params.require(:password))
      return render json: { message: "メールアドレスまたはパスワードが違います" }, status: :unauthorized
    end
    if user.email_verified_at.blank?
      return render json: { message: "メールアドレスを確認してください" }, status: :forbidden
    end

    plain_token = SecureRandom.hex(32)
    SessionToken.create!(
      user:,
      token_hash: Digest::SHA256.hexdigest(plain_token),
      expires_at: 7.days.from_now,
      user_agent: request.user_agent,
      ip_address: request.remote_ip
    )
    cookies[:sns_session] = {
      value: plain_token,
      httponly: true,
      same_site: :lax,
      secure: false,
      path: "/",
      expires: 7.days.from_now
    }

    render json: { message: "ログインしました" }
  end

  def logout
    SessionToken.find_by(token_hash: Digest::SHA256.hexdigest(cookies[:sns_session].to_s))&.destroy!
    cookies.delete(:sns_session, path: "/")

    head :no_content
  end

  def me
    user = require_user
    return unless user

    render json: user_dto(user).merge(email: user.email)
  end

  def update_me
    user = require_user
    return unless user

    user.display_name = params[:displayName] if params.key?(:displayName)
    user.bio = params[:bio].to_s if params.key?(:bio)
    user.avatar_url = params[:avatarUrl] if params.key?(:avatarUrl)
    user.save!

    render json: user_dto(user)
  end

  def create_avatar_upload_url
    return unless require_user

    extension = params[:contentType] == "image/png" ? "png" : "jpg"
    filename = "#{SecureRandom.uuid}.#{extension}"
    url = "#{request.base_url}/uploads/avatars/#{filename}"

    render json: { uploadUrl: url, publicUrl: url }
  end

  def upload_avatar
    directory = Rails.root.join("storage", "avatars")
    FileUtils.mkdir_p(directory)
    File.binwrite(directory.join(params[:filename]), request.raw_post)

    head :no_content
  end

  def show_avatar
    path = Rails.root.join("storage", "avatars", params[:filename])
    return head :not_found unless File.file?(path)

    send_file path, disposition: "inline"
  end

  def create_post
    user = require_user
    return unless user

    post = Post.create!(user:, content: params.require(:content))
    render json: post_dto(post, user), status: :created
  end

  def posts
    user = require_user
    return unless user

    render json: Post.includes(:user, :likes).order(created_at: :desc).limit(50).map { |post| post_dto(post, user) }
  end

  def timeline
    user = require_user
    return unless user

    followed_ids = Follow.where(follower_id: user.id).pluck(:followed_id)
    ids = ([user.id] + followed_ids).uniq
    render json: Post.includes(:user, :likes).where(user_id: ids).order(created_at: :desc).limit(50).map { |post| post_dto(post, user) }
  end

  def delete_post
    user = require_user
    return unless user

    post = Post.find(params[:id])
    return render json: { message: "投稿を削除できません" }, status: :forbidden if post.user_id != user.id

    post.destroy!
    head :no_content
  end

  def like_post
    user = require_user
    return unless user

    post = Post.find(params[:id])
    Like.find_or_create_by!(user:, post:)
    render json: post_dto(post.reload, user)
  end

  def unlike_post
    user = require_user
    return unless user

    post = Post.find(params[:id])
    Like.find_by(user:, post:)&.destroy!
    render json: post_dto(post.reload, user)
  end

  def profile
    viewer = require_user
    return unless viewer

    user = User.find_by!(username: params[:username])
    render json: user_dto(user).merge(
      followersCount: Follow.where(followed_id: user.id).count,
      followingCount: Follow.where(follower_id: user.id).count,
      isFollowing: Follow.exists?(follower_id: viewer.id, followed_id: user.id)
    )
  end

  def user_posts
    viewer = require_user
    return unless viewer

    user = User.find_by!(username: params[:username])
    render json: user.posts.includes(:user, :likes).order(created_at: :desc).map { |post| post_dto(post, viewer) }
  end

  def follow
    viewer = require_user
    return unless viewer

    user = User.find_by!(username: params[:username])
    Follow.find_or_create_by!(follower: viewer, followed: user) if viewer.id != user.id
    profile
  end

  def unfollow
    viewer = require_user
    return unless viewer

    user = User.find_by!(username: params[:username])
    Follow.find_by(follower: viewer, followed: user)&.destroy!
    profile
  end

  def conversations
    user = require_user
    return unless user

    records = Conversation.includes(:user_one, :user_two).where("user_one_id = ? OR user_two_id = ?", user.id, user.id).order(updated_at: :desc)
    render json: records.map { |conversation| conversation_dto(conversation, user) }
  end

  def create_conversation
    user = require_user
    return unless user

    partner = User.find_by!(username: params.require(:username))
    return render json: { message: "自分とは会話を開始できません" }, status: :unprocessable_entity if partner.id == user.id

    conversation = Conversation.between(user, partner)
    render json: conversation_dto(conversation, user), status: :created
  end

  def messages
    user = require_user
    return unless user

    conversation = Conversation.find(params[:id])
    return render json: { message: "会話に参加していません" }, status: :forbidden unless conversation.participant?(user)

    render json: conversation.messages.order(:created_at).map { |message| message_dto(message) }
  end

  def create_message
    user = require_user
    return unless user

    conversation = Conversation.find(params[:id])
    return render json: { message: "会話に参加していません" }, status: :forbidden unless conversation.participant?(user)

    message = Message.create!(conversation:, sender: user, content: params.require(:content))
    conversation.touch
    render json: message_dto(message), status: :created
  end

  private

  def user_dto(user)
    {
      id: user.id,
      username: user.username,
      displayName: user.display_name,
      bio: user.bio,
      avatarUrl: user.avatar_url
    }
  end

  def post_dto(post, viewer)
    post.association(:likes).loaded? || post.likes.load
    {
      id: post.id,
      content: post.content,
      createdAt: post.created_at.iso8601(6),
      author: user_dto(post.user),
      likeCount: post.likes.size,
      likedByMe: post.likes.any? { |like| like.user_id == viewer.id }
    }
  end

  def conversation_dto(conversation, viewer)
    last_message = conversation.messages.order(created_at: :desc).first
    {
      id: conversation.id,
      partner: user_dto(conversation.partner_for(viewer)),
      lastMessage: last_message ? message_dto(last_message) : nil
    }
  end

  def message_dto(message)
    {
      id: message.id,
      conversationId: message.conversation_id,
      senderId: message.sender_id,
      content: message.content,
      createdAt: message.created_at.iso8601(6)
    }
  end
end
