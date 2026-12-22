# frozen_string_literal: true

require 'rails_helper'

RSpec.describe Types::MultiRange do
  let(:type) { nil }
  let(:codec) { Types::MultiRange.new(type) }

  describe 'nil' do
    it 'serializes' do
      expect(codec.serialize(nil)).to eq(nil)
    end

    it 'deserializes' do
      expect(codec.deserialize(nil)).to eq(nil)
    end
  end

  describe 'empty range' do
    it 'serializes' do
      expect(codec.serialize([])).to eq('{}')
    end

    it 'deserializes' do
      expect(codec.deserialize('{}')).to eq([])
    end
  end

  describe 'timestamps' do
    let(:type) { ActiveRecord::ConnectionAdapters::PostgreSQL::OID::Timestamp.new }

    describe 'end-exclusive ranges' do
      it 'serializes' do
        expect(
          codec.serialize([Time.parse('2000-10-20 00:00:00 UTC')...Time.parse('2000-10-30 00:00:00 UTC')]),
        ).to eq('{["2000-10-20 00:00:00 UTC","2000-10-30 00:00:00 UTC")}')
      end

      it 'deserializes' do
        expect(
          codec.deserialize('{["2000-10-20 00:00:00 UTC","2000-10-30 00:00:00 UTC")}'),
        ).to eq([Time.parse('2000-10-20 00:00:00 UTC')...Time.parse('2000-10-30 00:00:00 UTC')])
      end
    end

    describe 'end-inclusive ranges' do
      it 'serializes' do
        expect(
          codec.serialize([Time.parse('2000-10-20 00:00:00 UTC')..Time.parse('2000-10-30 00:00:00 UTC')]),
        ).to eq('{["2000-10-20 00:00:00 UTC","2000-10-30 00:00:00 UTC"]}')
      end

      it 'deserializes' do
        expect(
          codec.deserialize('{["2000-10-20 00:00:00 UTC","2000-10-30 00:00:00 UTC"]}'),
        ).to eq([Time.parse('2000-10-20 00:00:00 UTC')..Time.parse('2000-10-30 00:00:00 UTC')])
      end
    end
  end
end
