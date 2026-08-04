# frozen_string_literal: true

# == Schema Information
#
# Table name: users
#
#  id                    :uuid             not null, primary key
#  email                 :string           not null
#  name                  :string
#  created_at            :datetime         not null
#  updated_at            :datetime         not null
#  interface_language_id :enum             not null, indexed
#
# Indexes
#
#  index_users_on_interface_language_id  (interface_language_id)
#
# Foreign Keys
#
#  fk_rails_...  (interface_language_id => languages.id)
#
class User < ApplicationRecord
  belongs_to_enum :interface_language, class_name: 'Language'
  has_many :user_abilities, dependent: :destroy

  validates :email, email: { use_blocklist: false }
  validates :name, length: { maximum: 20 }

  validates_all_not_null_columns!
  validates_all_string_columns!

  def effective_permissions
    abilities = user_abilities.map(&:ability)
    Permissions.authenticated(abilities:)
  end

  def inactive?
    false
  end
end
