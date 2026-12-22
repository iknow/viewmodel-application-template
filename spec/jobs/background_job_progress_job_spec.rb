# frozen_string_literal: true

require 'rails_helper'

RSpec.describe BackgroundJobProgressJob do
  describe '.render_error' do
    subject { BackgroundJobProgressJob.render_error(error) }

    context 'with a ViewModel error' do
      let(:error) { ViewModel::Error.new(status: 400, code: 'Test.Error', detail: 'Visible detail') }

      it 'renders the error' do
        expect(subject).to include('status' => 400, 'code' => 'Test.Error', 'detail' => 'Visible detail')
      end
    end

    context 'with errors rendered as by Api::ApplicationController' do
      before(:each) do
        allow(Rails.env).to receive(:production?).and_return(true)
      end

      context 'with a missing record' do
        let(:error) { ActiveRecord::RecordNotFound.new('Record not found') }

        it 'renders the message with not found status' do
          expect(subject).to include('status' => 404, 'detail' => 'Record not found', 'code' => 'Exception.ActiveRecord::RecordNotFound')
        end
      end

      context 'with a parse error' do
        let(:error) { IknowParams::Parser::ParseError.new("Invalid parameter 'x'", 'x', 'y') }

        it 'renders the message with bad request status' do
          expect(subject).to include('status' => 400, 'detail' => "Invalid parameter 'x'")
        end
      end
    end

    context 'with an unexpected error' do
      let(:error) { RuntimeError.new('private detail') }

      it 'renders the message outside production' do
        expect(subject).to include('status' => 500, 'detail' => 'private detail')
      end

      context 'in production' do
        before(:each) do
          allow(Rails.env).to receive(:production?).and_return(true)
        end

        it 'renders only the class' do
          expect(subject).to include('status' => 500, 'detail' => 'An unexpected error occurred: RuntimeError')
          expect(subject.to_json).not_to include('private detail')
        end
      end
    end
  end
end
