require "test_helper"

class SnsApiTest < ActionDispatch::IntegrationTest
  test "sns api flow and logout cookie" do
    alice_cookie = register_verify_and_login("alice@example.com", "alice", "Alice")
    bob_cookie = register_verify_and_login("bob@example.com", "bob", "Bob")

    post "/posts", params: { content: "Railsから投稿" }, as: :json, headers: cookie_header(alice_cookie)
    assert_response :created
    post_id = response.parsed_body.fetch("id")
    assert_equal "Railsから投稿", response.parsed_body.fetch("content")

    get "/posts", as: :json, headers: cookie_header(bob_cookie)
    assert_response :success
    assert_equal "Railsから投稿", response.parsed_body.first.fetch("content")

    post "/posts/#{post_id}/likes", as: :json, headers: cookie_header(bob_cookie)
    assert_response :success
    assert_equal true, response.parsed_body.fetch("likedByMe")
    assert_equal 1, response.parsed_body.fetch("likeCount")

    post "/users/alice/follow", as: :json, headers: cookie_header(bob_cookie)
    assert_response :success
    assert_equal true, response.parsed_body.fetch("isFollowing")
    assert_equal 1, response.parsed_body.fetch("followersCount")

    post "/conversations", params: { username: "bob" }, as: :json, headers: cookie_header(alice_cookie)
    assert_response :created
    conversation_id = response.parsed_body.fetch("id")
    assert_equal "bob", response.parsed_body.fetch("partner").fetch("username")

    post "/conversations/#{conversation_id}/messages",
      params: { content: "リアルタイム前提の本文" },
      as: :json,
      headers: cookie_header(alice_cookie)
    assert_response :created
    assert_equal "リアルタイム前提の本文", response.parsed_body.fetch("content")

    get "/conversations/#{conversation_id}/messages", as: :json, headers: cookie_header(bob_cookie)
    assert_response :success
    assert_equal "リアルタイム前提の本文", response.parsed_body.first.fetch("content")

    post "/auth/logout", headers: cookie_header(alice_cookie)
    assert_response :no_content
    assert_match(/sns_session=;/, response.headers["Set-Cookie"])
  end

  test "unverified user cannot login" do
    post "/auth/register",
      params: {
        email: "unverified@example.com",
        username: "unverified",
        displayName: "Unverified",
        password: "password123"
      },
      as: :json
    assert_response :created

    post "/auth/login",
      params: { email: "unverified@example.com", password: "password123" },
      as: :json
    assert_response :forbidden
  end

  private

  def register_verify_and_login(email, username, display_name)
    post "/auth/register",
      params: {
        email:,
        username:,
        displayName: display_name,
        password: "password123"
      },
      as: :json
    assert_response :created

    token = EmailVerificationToken.joins(:user).find_by!(users: { email: }).token
    get "/auth/verify-email?token=#{token}", as: :json
    assert_response :success

    post "/auth/login", params: { email:, password: "password123" }, as: :json
    assert_response :success

    response.cookies.fetch("sns_session")
  end

  def cookie_header(value)
    { "Cookie" => "sns_session=#{value}" }
  end
end
