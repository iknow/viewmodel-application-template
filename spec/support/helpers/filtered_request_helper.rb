# frozen_string_literal: true

module FilteredRequestHelper
  extend ActiveSupport::Concern
  extend RSpec::Matchers::DSL

  # A extension of contain_exactly, reporting only the expected and actual ids
  # rather than full serializations.
  class ContainExactlyViewmodelIds < RSpec::Matchers::BuiltIn::ContainExactly
    def expected_collection_line
      message_line('expected collection contained ids', simplify_expectations(expected), true)
    end

    def actual_collection_line
      message_line('actual collection contained ids', actual.map { _1['id'] })
    end

    def missing_elements_line
      message_line('the missing element ids were', simplify_expectations(missing_items), true)
    end

    def extra_elements_line
      message_line('the extra element ids were', extra_items.map { _1['id'] })
    end

    def simplify_expectations(expectations)
      expectations.map do |expectation|
        case expectation
        when RSpec::Matchers::BuiltIn::Include
          expectation.expected['id']
        else
          expectation
        end
      end
    end
  end

  # Shared examples to test controller method filtering. Requires from context:
  # `request_url`
  # `filters`: a map of { filter_name => filter_value } that will return exactly one result.
  # `expected_result`: the value that should be returned from the filtered results
  included do
    shared_examples_for 'a filtered request' do |strategy: :both|
      def match_expected_result
        expected_results = Array.wrap(expected_result)

        expected_matchers = expected_results.map do |result|
          have_key(ViewModel::TYPE_ATTRIBUTE) && include(ViewModel::ID_ATTRIBUTE => result.id)
        end

        ContainExactlyViewmodelIds.new(expected_matchers)
      end

      # Ensure the expected result is materialized
      let!(:expected_result) { super() }

      if strategy == :default
        it 'should return a filtered result using default' do
          make_request(params: { **filters })
          expect(response).to be_json_success_response(200)
          expect(response_data).to match_expected_result
          additional_expectations
        end
      else
        # Explicitly select one or both strategies
        unless strategy == :search
          it 'should return a filtered result using scope' do
            make_request(params: { **filters, resolution_strategy: 'scope' })
            expect(response).to be_json_success_response(200)
            expect(response_data).to match_expected_result
            additional_expectations
          end
        end

        unless strategy == :scope
          it 'should return a filtered result using search' do
            make_request(params: { **filters, resolution_strategy: 'search' })
            expect(response).to be_json_success_response(200)
            expect(response_data).to match_expected_result
            additional_expectations
          end
        end
      end
    end
  end
end
