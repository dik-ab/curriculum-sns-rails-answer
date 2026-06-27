class Conversation < ApplicationRecord
  belongs_to :user_one, class_name: "User"
  belongs_to :user_two, class_name: "User"
  has_many :messages, dependent: :destroy

  def self.between(first_user, second_user)
    one_id, two_id = [first_user.id, second_user.id].sort
    find_or_create_by!(user_one_id: one_id, user_two_id: two_id)
  end

  def participant?(user)
    user_one_id == user.id || user_two_id == user.id
  end

  def partner_for(user)
    user_one_id == user.id ? user_two : user_one
  end
end
