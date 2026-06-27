class ApplicationController < ActionController::API
  include ActionController::Cookies

  before_action :set_cors_headers

  rescue_from ActiveRecord::RecordNotFound do
    render json: { message: "見つかりません" }, status: :not_found
  end

  def preflight
    head :no_content
  end

  private

  def current_user
    token = cookies[:sns_session]
    return nil if token.blank?

    SessionToken.active.find_by(token_hash: Digest::SHA256.hexdigest(token))&.user
  end

  def require_user
    user = current_user
    return user if user

    render json: { message: "ログインが必要です" }, status: :unauthorized
    nil
  end

  def set_cors_headers
    origin = request.headers["Origin"]
    allowed_origins = ENV.fetch(
      "FRONTEND_ORIGINS",
      "http://localhost:5173,http://127.0.0.1:5173,http://localhost:5180,http://127.0.0.1:5180,http://localhost:5181,http://127.0.0.1:5181,http://localhost:5182,http://127.0.0.1:5182"
    ).split(",").map(&:strip)

    if origin.present? && allowed_origins.include?(origin)
      response.headers["Access-Control-Allow-Origin"] = origin
      response.headers["Access-Control-Allow-Credentials"] = "true"
    end
    response.headers["Vary"] = "Origin"
    response.headers["Access-Control-Allow-Headers"] = "Content-Type, Accept"
    response.headers["Access-Control-Allow-Methods"] = "GET, POST, PATCH, PUT, DELETE, OPTIONS"
  end
end
