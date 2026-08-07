class ExampleUserSearch < ActiveRecord::Migration[8.1]
  def change
    create_table :user_indexes, id: false do |t|
      t.references :user, type: :uuid, null: false, foreign_key: { on_delete: :cascade }, index: { unique: true }
      t.column :search_index, :tsvector
      t.index :search_index, using: :gin
    end
  end
end
