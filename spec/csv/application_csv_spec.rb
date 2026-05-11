# frozen_string_literal: true

require 'rails_helper'

RefinedUserCsv = UserCsv.clone

RefinedUserCsv.instance_eval do
  self.viewmodel_class = UserView

  aggregate_scope Aggregates::ExampleAggregates do
    Ability.where(id: Ability.values.first.id)
  end
end

RSpec.describe UserCsv do
  include ViewModelHelper
  include CsvHelper

  subject { UserCsv.new }

  let_factory(:user)

  describe 'aggregate scope refinement' do
    context 'refined' do
      subject do
        RefinedUserCsv.new
      end

      let(:column_expectations) do
        { total_abilities: '1' }
      end

      include_examples 'serializes the column expectations'
    end

    context 'unrefined' do
      let(:column_expectations) do
        { total_abilities: Ability.values.size.to_s }
      end

      include_examples 'serializes the column expectations'
    end
  end
end
