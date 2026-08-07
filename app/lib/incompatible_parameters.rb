# frozen_string_literal: true

class IncompatibleParameters < ViewModel::AbstractError
  status 400
  code 'Request.IncompatibleParameters'

  def initialize(filters:, page: nil, with_scope: false, strategy: :either)
    super()

    @strategy = strategy
    @with_scope = with_scope
    @search_only = []
    @scope_only  = []

    filters.each_filter do |filter, value|
      if filter.can_search?(value) && !filter.can_scope?(value)
        @search_only << filter.name
      elsif filter.can_scope?(value) && !filter.can_search?(value)
        @scope_only << filter.name
      end
    end

    if page.can_search? && !page.can_scope?
      @search_only << page.name
    elsif page.can_scope? && !page.can_search?
      @scope_only << page.name
    end
  end

  def detail
    'Specified filters, pagination, and/or scope can not be used for this action: '\
    "Incompatible with '#{@strategy}' lookup strategy."
  end

  def meta
    {
      strategy:    @strategy,
      scope_only:  @scope_only,
      search_only: @search_only,
      with_scope:  @with_scope,
    }
  end
end
