# frozen_string_literal: true

class Api::UsersController < Api::ViewModelController
  self.viewmodel_class = UserView
  self.access_control = UserAccessControl
  search_with UserSearch

  include CsvRendering
  self.csv_class = UserCsv

  include SupplementaryAggregates
  add_supplementary_aggregates Aggregates::ExampleAggregates

  request_filter(:email) do
    format ParamSerializers::LowercaseString
    scope { |email| User.where(email:) }
  end

  def current
    authorize_user!

    User.transaction do
      user_view = viewmodel_class.new(current_resource_owner)
      id = current_resource_owner.id

      add_supplementary_data(:total_permissions,
                             { id => PermissionsView.new(current_resource_owner.effective_permissions) })

      add_supplementary_data(:authenticated_permissions,
                             { id => PermissionsView.new(permissions) })

      render_viewmodel(user_view, serialize_context: new_serialize_context)
    end
  end
end
