# frozen_string_literal: true

class PermissionsView < ViewModel::Record
  self.schema_version = 1

  attribute :authenticated
  attribute :abilities, array: true, format: ParamSerializers::Ability

  def authenticated
    model.authenticated?
  end
end
