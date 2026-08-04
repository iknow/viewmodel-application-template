class AddAbilities < ActiveRecord::Migration[7.0]
  include ActsAsEnumHelper
  def change
    create_acts_as_enum :abilities

    create_table "user_abilities", id: :uuid, default: -> { "uuid_generate_v1mc()" }, force: :cascade do |t|
      t.enum "ability_id", null: false, enum_type: "ability"
      t.uuid "user_id", null: false
      t.index ["ability_id"], name: "index_user_abilities_on_ability_id"
      t.index ["user_id"], name: "index_user_abilities_on_user_id"
      t.unique_constraint ["user_id", "ability_id"], deferrable: :deferred, name: "user_abilities_unique_on_user_id_and_ability_id"
    end

    add_foreign_key "user_abilities", "users", column: "user_id"
    add_foreign_key "user_abilities", "abilities", column: "ability_id"
  end
end
