# frozen_string_literal: true

module AggregateScopeAdjustment
  extend ActiveSupport::Concern

  class_methods do
    def aggregate_scopes
      @aggregate_scopes ||= {}
      @aggregate_scopes
    end

    def aggregate_scope?(aggregate)
      aggregate_scopes.has_key?(aggregate)
    end

    def aggregate_scope_for(aggregate)
      aggregate_scopes.fetch(aggregate).call
    end

    def aggregate_scope(aggregate, &block)
      unless aggregate.is_a?(Class) && aggregate < Aggregates::ApplicationAggregate
        raise ArgumentError.new('Scope refining is only supported for ApplicationAggregate type aggregates')
      end

      if aggregate_scopes.has_key?(aggregate)
        raise ArgumentError.new("Scope refine already defined for #{aggregate.name}")
      end


      aggregate_scopes[aggregate] = block
    end
  end
end
