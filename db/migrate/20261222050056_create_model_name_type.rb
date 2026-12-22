class CreateModelNameType < ActiveRecord::Migration[8.1]
  # Members added after this are maintained by the update_model_name_enum
  # initializer.
  def up
    model_names = ApplicationRecord.descendants
                    .reject(&:abstract_class?)
                    .map { |model| connection.quote(model.name) }
                    .sort
                    .join(', ')

    execute("CREATE TYPE model_name AS ENUM (#{model_names})")
  end

  def down
    execute('DROP TYPE model_name')
  end
end
