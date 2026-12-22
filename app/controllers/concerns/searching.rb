# frozen_string_literal: true

##
# Provides paginated search functionality for controllers using
# ApplicationSearch subclasses.
module Searching
  extend ActiveSupport::Concern

  class_methods do
    def search_with(search_class)
      unless search_class.is_a?(Class) && search_class < ApplicationSearch
        raise ArgumentError.new('Search class must be an ApplicationSearch')
      end

      searchable!
      @default_search_class = search_class
    end

    def default_search_class
      unless searchable?
        raise RuntimeError.new("Search class is not defined for #{self.name}. "\
                               'Set using `search_with` before performing search.')
      end

      @default_search_class
    end

    def searchable!
      @searchable = true
    end

    def searchable?
      @searchable
    end
  end

  def perform_search(query_string, filters: nil, page: nil, translation_language: nil,
                     with: self.class.search_class, lock: nil, filter_only: false)
    with.model_class.transaction do
      search = with.new(query_string, filters:, page:, filter_only:, translation_language:, controller: self)

      models    = search.load_models(lock:)
      model_ids = models.each_with_object(Set.new) { |m, s| s << m.id }

      # We may not have been able to resolve models for each of the ES results:
      # filter stale entities from total counts and supplementary data
      stale_count = search.size - models.size
      total_count = search.total - stale_count
      add_response_metadata(:search, SearchResultView.new(total_count, stale_count))

      if page
        last_page = !page.size_limit? || (page.start + page.page_size) >= search.total
        add_response_metadata(:pagination, PaginationView.new(page, last_page:, total_count:))
      end

      search.supplementary_data.each do |field_name, data|
        data.filter! { |id, _| model_ids.include?(id) }

        add_supplementary_data(field_name, data)
      end

      models
    end

  rescue Elasticsearch::Transport::Transport::Errors::BadRequest => ex
    # The transport error is retained as the cause, so that it's sent to
    # Honeybadger.
    raise SearchRequestRejected.from_transport_error(ex)
  end

  # Elasticsearch::Transport reports a rejected request with the message "[status]
  # body", where the body is ES's structured JSON error. That includes internal
  # such as index and node names and query details, so limit to only the types
  # and reasons of the root causes.
  class SearchRequestRejected < ViewModel::AbstractError
    status 502
    code 'Search.BadRequest'
    detail 'The search service rejected the search request'

    TRANSPORT_MESSAGE    = /\A\[\d+\] (?<body>.*)\z/m
    RESULT_WINDOW_REASON = /\AResult window is too large, from \+ size must be less than or equal to: \[(?<max>\d+)\] but was \[(?<requested>\d+)\]/
    MAX_REASON_LENGTH    = 500

    attr_reader :root_causes

    def self.from_transport_error(transport_error)
      root_causes = parse_root_causes(parse_search_error(transport_error.message))

      window = root_causes.lazy.filter_map { |cause| RESULT_WINDOW_REASON.match(cause[:reason]) }.first
      if window
        ResultWindowTooLarge.new(max_result_window: window[:max].to_i, requested: window[:requested].to_i)
      else
        new(root_causes)
      end
    end

    def self.parse_search_error(message)
      match = TRANSPORT_MESSAGE.match(message)
      return nil unless match

      JSON.parse(match[:body])['error']
    rescue JSON::ParserError, TypeError
      nil
    end

    def self.parse_root_causes(search_error)
      return [] unless search_error.is_a?(Hash)

      index_names = collect_index_names(search_error)

      Array.wrap(search_error['root_cause'].presence || search_error).filter_map do |cause|
        next unless cause.is_a?(Hash) && cause['type'].is_a?(String)

        # Sanitize index names in the reason
        reason = cause['reason'].to_s
        index_names.each { |name| reason = reason.gsub(name, 'index') }

        { type: cause['type'], reason: reason.truncate(MAX_REASON_LENGTH) }
      end.uniq
    end

    # Identify index names mentioned in the response to sanitize in reason strings
    def self.collect_index_names(value, names = Set.new)
      case value
      when Hash
        value.each do |key, child|
          if key == 'index' && child.is_a?(String)
            names << child
          else
            collect_index_names(child, names)
          end
        end
      when Array
        value.each { |child| collect_index_names(child, names) }
      end

      names
    end

    def initialize(root_causes)
      @root_causes = root_causes
      super()
    end

    def meta = { root_causes: }
  end

  # Searches can only page through a limited number of results.
  class ResultWindowTooLarge < ViewModel::AbstractError
    status 400
    code 'Search.ResultWindowTooLarge'

    attr_reader :max_result_window, :requested

    def initialize(max_result_window:, requested:)
      @max_result_window = max_result_window
      @requested         = requested
      super()
    end

    def detail = "Search results may only be paged up to #{max_result_window}, but #{requested} were requested"

    def meta = { max_result_window:, requested: }
  end

  class SearchResultView < ViewModel
    attributes :total_count
    attributes :stale_results
  end
end
