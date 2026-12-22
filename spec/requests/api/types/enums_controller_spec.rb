# frozen_string_literal: true

require 'rails_helper'

RSpec.describe 'Api::Types::EnumsController', type: :request do
  describe 'GET /api/types/languages' do
    let(:request_url) { api_type_url('languages') }
    let(:expected_result) do
      be_a(Hash) &
        include(
          ViewModel::TYPE_ATTRIBUTE => 'Type.Language',
          'members' => all(include('enum_constant' => String)),
        )
    end

    include_examples 'responds successfully with result'
  end

  describe 'GET /api/types/:id with an unknown enum type' do
    let(:request_url) { api_type_url('not_an_enums') }

    include_examples 'rejects the request', status: 400, code: 'Exception.IknowParams::Parser::ParseError'
  end

  describe 'GET /api/types/:id with a non-enum constant' do
    let(:leak_canary) { "leak-canary-#{SecureRandom.hex(8)}" }

    around do |example|
      ENV['LEAK_CANARY'] = leak_canary
      example.run
    ensure
      ENV.delete('LEAK_CANARY')
    end

    ['ENV', 'ENVS', 'Object::ENV', '::ENV'].each do |id|
      context "with id '#{id}'" do
        let(:request_url) { api_type_url(id) }

        include_examples 'rejects the request', status: 400, code: 'Exception.IknowParams::Parser::ParseError'

        local_expectations do
          expect(response.body).not_to include(leak_canary)
        end
      end
    end
  end
end
