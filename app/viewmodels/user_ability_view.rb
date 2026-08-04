# frozen_string_literal: true

class UserAbilityView < ApplicationView
  self.model_class = UserAbility
  self.schema_version = 1

  attribute :ability, format: ParamSerializers::Ability
end
