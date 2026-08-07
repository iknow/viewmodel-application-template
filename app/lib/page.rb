# frozen_string_literal: true

# A parsed pagination result, specifying a given order and window
Page = Value.new(:name, :order, :direction, :start, :page_size, :compute_total_count) do
  # Apply this Page's ordering to the scope
  def apply_pagination(scope, filter_values, controller: nil)
    ordering_scope = order.scope_for(direction, filter_values, controller:)

    if scope.nil?
      scope = ordering_scope.klass.all
    end

    if order.wrap_scope? || compute_total_count?
      scope = wrap_scope(scope)
    end

    scope = scope.merge(ordering_scope)

    # For discussion of the performance implications of this, see
    # https://github.com/iknow/eikaiwa_content/pull/3564#issuecomment-3957624757
    if compute_total_count?
      scope = scope.select('count(*) OVER () AS pagination_total_count')
    end

    if start > 0
      scope = scope.offset(start)
    end

    # Request one more record than the page size so we can determine whether
    # we're the last page even if we don't have the total count.
    if size_limit?
      scope = scope.limit(page_size + 1)
    end

    scope
  end

  def wrap_scope(scope)
    model = scope.klass
    model.from(scope, model.table_name)
      .select("#{PG::Connection.quote_ident(model.table_name)}.*")
  end

  def compute_total_count?
    compute_total_count
  end

  def size_limit?
    page_size > 0
  end

  delegate :can_scope?, :can_scope!, :can_search?, :can_search!, to: :order
end
