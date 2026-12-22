# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Searching::SearchRequestRejected do
  # Error bodies as returned by the search service
  def transport_error(body)
    Elasticsearch::Transport::Transport::Errors::BadRequest.new("[400] #{body}")
  end

  subject { Searching::SearchRequestRejected.from_transport_error(transport_error(body)) }

  context 'with a result window error' do
    let(:reason) do
      'Result window is too large, from + size must be less than or equal to: [10000] but was [20010]. ' \
        'See the scroll api for a more efficient way to request large data sets. ' \
        'This limit can be set by changing the [index.max_result_window] index level setting.'
    end

    let(:body) do
      {
        error: {
          root_cause: [{ type: 'illegal_argument_exception', reason: }],
          type: 'search_phase_execution_exception',
          reason: 'all shards failed',
          phase: 'query',
          grouped: true,
          failed_shards: [{ shard: 0, index: 'test_blocked_email_domains', node: 'yKUal9xES9iqYrrO54k67Q', reason: { type: 'illegal_argument_exception', reason: } }],
        },
        status: 400,
      }.to_json
    end

    it 'is reported as a client error with the limit' do
      expect(subject).to be_a(Searching::ResultWindowTooLarge)
      expect(subject.status).to eq(400)
      expect(subject.meta).to eq(max_result_window: 10_000, requested: 20_010)
    end
  end

  context 'with a query error' do
    let(:body) do
      {
        error: {
          root_cause: [{ type: 'query_shard_exception', reason: 'No mapping found for [no_such_field] in order to sort on',
                         index: 'test_blocked_email_domains', index_uuid: 'UbcDtjAYR6mjQeFLpMOw_g' }],
          type: 'search_phase_execution_exception',
          reason: 'all shards failed',
          failed_shards: [{ shard: 0, index: 'test_blocked_email_domains', node: 'yKUal9xES9iqYrrO54k67Q',
                            reason: { type: 'query_shard_exception', reason: 'failed on [test_blocked_email_domains]' } }],
        },
        status: 400,
      }.to_json
    end

    it 'reports only the root causes' do
      expect(subject.status).to eq(502)
      expect(subject.code).to eq('Search.BadRequest')
      expect(subject.detail).to eq('The search service rejected the search request')
      expect(subject.meta).to eq(root_causes: [{ type: 'query_shard_exception', reason: 'No mapping found for [no_such_field] in order to sort on' }])
    end

    it 'omits internal details from the rendered error' do
      rendered = subject.view.serialize_to_hash(serialize_context: ViewModel::ErrorView.new_serialize_context).to_json
      expect(rendered).not_to include('UbcDtjAYR6mjQeFLpMOw_g', 'yKUal9xES9iqYrrO54k67Q', 'failed_shards')
    end

    it 'parses the complete error for reporting' do
      expect(Searching::SearchRequestRejected.parse_search_error(transport_error(body).message)).to include('failed_shards')
    end
  end

  context 'with an index name in a root cause reason' do
    let(:body) do
      { error: { root_cause: [{ type: 'index_not_found_exception', reason: 'no such index [test_blocked_email_domains]', index: 'test_blocked_email_domains' }] } }.to_json
    end

    it 'redacts the index name' do
      expect(subject.root_causes).to eq([{ type: 'index_not_found_exception', reason: 'no such index [index]' }])
    end
  end

  context 'with an error from the search service' do
    before(:each) { BlockedEmailDomainsIndex.reset! }

    let(:transport_error) do
      BlockedEmailDomainsIndex.query(match_all: {}).offset(20_000).limit(10).to_a
    rescue Elasticsearch::Transport::Transport::Errors::BadRequest => e
      e
    end

    subject { Searching::SearchRequestRejected.from_transport_error(transport_error) }

    it 'is parsed from the transport error' do
      expect(transport_error).to be_a(Elasticsearch::Transport::Transport::Errors::BadRequest)
      expect(subject).to be_a(Searching::ResultWindowTooLarge)
      expect(subject.meta).to eq(max_result_window: 10_000, requested: 20_010)
    end
  end

  context 'with an unstructured error' do
    let(:body) { 'something went wrong at 10.0.0.1' }

    it 'reports no causes' do
      expect(subject.root_causes).to eq([])
      expect(subject.meta).to eq(root_causes: [])
    end
  end
end
