class CreateSnsTables < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :email, null: false
      t.string :username, null: false
      t.string :display_name, null: false
      t.string :bio, null: false, default: ""
      t.string :avatar_url
      t.string :password_digest, null: false
      t.datetime :email_verified_at
      t.timestamps
    end
    add_index :users, :email, unique: true
    add_index :users, :username, unique: true

    create_table :session_tokens do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token_hash, null: false
      t.datetime :expires_at, null: false
      t.string :user_agent
      t.string :ip_address
      t.timestamps
    end
    add_index :session_tokens, :token_hash, unique: true

    create_table :email_verification_tokens do |t|
      t.references :user, null: false, foreign_key: true
      t.string :token, null: false
      t.timestamps
    end
    add_index :email_verification_tokens, :token, unique: true

    create_table :posts do |t|
      t.references :user, null: false, foreign_key: true
      t.string :content, null: false, limit: 280
      t.timestamps
    end

    create_table :likes do |t|
      t.references :user, null: false, foreign_key: true
      t.references :post, null: false, foreign_key: true
      t.timestamps
    end
    add_index :likes, [:user_id, :post_id], unique: true

    create_table :follows do |t|
      t.references :follower, null: false, foreign_key: { to_table: :users }
      t.references :followed, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :follows, [:follower_id, :followed_id], unique: true

    create_table :conversations do |t|
      t.references :user_one, null: false, foreign_key: { to_table: :users }
      t.references :user_two, null: false, foreign_key: { to_table: :users }
      t.timestamps
    end
    add_index :conversations, [:user_one_id, :user_two_id], unique: true

    create_table :messages do |t|
      t.references :conversation, null: false, foreign_key: true
      t.references :sender, null: false, foreign_key: { to_table: :users }
      t.string :content, null: false, limit: 1000
      t.timestamps
    end
  end
end
