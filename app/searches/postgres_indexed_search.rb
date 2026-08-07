# frozen_string_literal: true

class PostgresIndexedSearch < ApplicationSearch
  class << self
    def uses_scope_filters?
      true
    end

    def model_class
      raise RuntimeError.new('Abstract method')
    end
  end

  RANK_ATTRIBUTE = '__ts_rank'

  delegate :model_class, to: :class

  def initialize(query_string, translation_language: nil, page:, filters:, controller:, filter_only: false)
    super()
    @controller = controller
    @supplementary_fields = []
    @translation_languages = [translation_language] if translation_language

    query = filter_only ? model_class.all : build_query(query_string)
    query = filter_query(query, filters)
    query = paginate_query(query, page, filters)
    query = select_fields(query)
    @query = query
  end

  def load_models(lock: nil)
    @load_models ||=
      begin
        scope = @query
        scope.lock(lock) if lock
        scope.to_a
      end
  end

  def size
    load_models.size
  end

  # ES offers this, but Postgres doesn't without extra work.
  def total
    size
  end

  def supplementary_data
    return {} if @supplementary_fields.blank?

    @supplementary_fields.index_with do |field_name|
      load_models.to_h do |model|
        [model.id, model[field_name]]
      end
    end
  end

  # May be called during query building to request that the value of a given
  # column name in the index query be collected for the response's supplementary
  # metadata. This is quite a limited model, because it only allows
  # supplementary data to be literal column names, rather than computed values.
  def record_supplementary_data(field_name)
    @supplementary_fields << field_name.to_s
  end

  def search_scope
    model_class.all
  end

  def search_expression
    raise RuntimeError.new('Abstract method')
  end

  def build_query(query_string)
    quoted_string = ApplicationRecord.connection.quote(query_string)
    expression = self.search_expression

    search_scope
      .joins("CROSS JOIN websearch_to_tsquery('english', #{quoted_string}) query")
      .where("query @@ #{expression}")
      .select("#{model_class.table_name}.*")
      .select("ts_rank_cd(#{expression}, query) AS #{RANK_ATTRIBUTE}")
  end

  def filter_query(query, filters)
    return query unless filters

    filter_scope = filters.scope(controller: @controller)
    return query unless filter_scope

    query.merge(filter_scope)
  end

  def paginate_query(query, page, filters)
    if page
      page.apply_pagination(query, filters, controller: @controller)
    else
      query.limit(MAX_UNPAGINATED_RESULTS)
    end
  end

  def select_fields(query)
    @supplementary_fields.inject(query) do |q, field|
      quoted = ApplicationRecord.connection.quote_column_name(field)
      q.select(quoted)
    end
  end
end
