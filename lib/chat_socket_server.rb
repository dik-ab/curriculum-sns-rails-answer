require "faye/websocket"
require "json"
require "rack/utils"

class ChatSocketServer
  KEEPALIVE_TIME = 15

  def initialize(app)
    @app = app
    @rooms = Hash.new { |hash, key| hash[key] = {} }
    @mutex = Mutex.new
  end

  def call(env)
    return @app.call(env) unless env["PATH_INFO"] == "/chat" && Faye::WebSocket.websocket?(env)

    socket = Faye::WebSocket.new(env, nil, { ping: KEEPALIVE_TIME })
    user = user_from_env(env)
    joined_rooms = {}

    socket.on :open do |_event|
      socket.close unless user
    end

    socket.on :message do |event|
      next unless user

      payload = JSON.parse(event.data)
      case payload["type"]
      when "joinConversation"
        conversation = Conversation.find_by(id: payload["conversationId"].to_i)
        next unless conversation&.participant?(user)

        @mutex.synchronize do
          @rooms[conversation.id][socket.object_id] = socket
          joined_rooms[conversation.id] = true
        end
      when "sendMessage"
        conversation = Conversation.find_by(id: payload["conversationId"].to_i)
        content = payload["content"].to_s.strip
        next if conversation.nil? || !conversation.participant?(user) || content.empty? || content.length > 1000

        message = Message.create!(conversation:, sender: user, content:)
        conversation.touch
        broadcast(conversation.id, type: "newMessage", message: message_dto(message))
      end
    rescue JSON::ParserError
      next
    end

    socket.on :close do |_event|
      @mutex.synchronize do
        joined_rooms.each_key do |conversation_id|
          @rooms[conversation_id].delete(socket.object_id)
          @rooms.delete(conversation_id) if @rooms[conversation_id].empty?
        end
      end
    end

    socket.rack_response
  end

  private

  def user_from_env(env)
    token = Rack::Utils.parse_cookies(env)["sns_session"]
    return nil if token.nil? || token.empty?

    SessionToken.active.find_by(token_hash: Digest::SHA256.hexdigest(token))&.user
  end

  def broadcast(conversation_id, packet)
    encoded = JSON.generate(packet)
    @mutex.synchronize do
      @rooms[conversation_id].each_value { |socket| socket.send(encoded) }
    end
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
