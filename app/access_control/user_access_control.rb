# frozen_string_literal: true

class UserAccessControl < ApplicationAccessControl
  view UserView.view_name do
    visible_if!('has viewUsers ability') do
      context.permissions.includes_ability?(Ability::VIEW_USERS)
    end

    visible_if!('self-viewing') do
      context.resource_owner == model
    end

    visible_if!('creating or created a new user') do
      view.new_model? || view.model.previously_new_record?
    end

    root_children_visible_if!('viewing children of a user') { true }

    editable_if!('has editUsers ability') do
      context.permissions.includes_ability?(Ability::EDIT_USERS)
    end

    edit_valid_if!('creating a new user') do
      changes.new?
    end
  end

  view UserAbilityView.view_name do
    edit_valid_if!('deleting ability as the user') do
      user = context.nearest_root_viewmodel.model
      changes.deleted? && user == context.resource_owner
    end

    edit_valid_if!('editing ability with edit users') do
      context.permissions.includes_ability?(Ability::EDIT_USERS)
    end
  end
end
