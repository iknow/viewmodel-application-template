# frozen_string_literal: true

class UserView < ApplicationView
  self.schema_version = 1
  root!

  require_dependency 'user_ability_view'

  attribute :email
  attribute :name
  attribute :interface_language, format: ParamSerializers::Language
  association :user_abilities

  include ConstrainedTimestamps
  timestamp_attributes

  def after_deserialize(deserialize_context:, changes:)
    return unless changes.changed_owned_tree?

    # Update the search index
    UserSearch.import!([model.id])
  end
end
