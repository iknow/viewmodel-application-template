# frozen_string_literal: true

class UserProfileView < ApplicationView
  self.model_class = User
  self.schema_version = 1
  root!

  attribute :name

  include ConstrainedTimestamps
  timestamp_attributes
end
