# frozen_string_literal: true

# == Schema Information
#
# Table name: user_abilities
#
#  id         :uuid             not null, primary key
#  ability_id :enum             not null, indexed, uniquely indexed => [user_id]
#  user_id    :uuid             not null, indexed, uniquely indexed => [ability_id]
#
# Indexes
#
#  index_user_abilities_on_ability_id               (ability_id)
#  index_user_abilities_on_user_id                  (user_id)
#  user_abilities_unique_on_user_id_and_ability_id  (user_id,ability_id) UNIQUE
#
# Foreign Keys
#
#  fk_rails_...  (ability_id => abilities.id)
#  fk_rails_...  (user_id => users.id)
#

class UserAbility < ApplicationRecord
  belongs_to :user
  belongs_to_enum :ability

  validates_all_not_null_columns!
  validates_all_string_columns!
end
