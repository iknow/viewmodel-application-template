# frozen_string_literal: true

# rubocop:disable Rails/TimeZone

require 'rails_helper'

RSpec.describe 'MonotonicTimeHelperSpec' do
  include ActiveSupport::Testing::TimeHelpers
  include MonotonicTimeHelper

  context 'with no freezing' do
    it 'returns timestamps exactly one second apart' do
      t1 = Time.now
      t2 = Time.now
      expect(t2 - t1).to eq(1)
    end
  end

  context 'with freezing' do
    around(:each) { |example| travel_to(utc_now_secs) { example.run } }
    it 'returns the same timestamp' do
      expect(Time.now).to eq(Time.now)
    end
  end

  context 'interactions with travel methods', skip: 'known to be broken' do
    it 'continues to work after travel_to and travel_back' do
      travel_to(Time.new(0))
      travel_back

      t1 = Time.now
      t2 = Time.now
      expect(t2 - t1).to eq(1)
    end

    it 'continues to work after travel_to with block' do
      travel_to(Time.at(0)) {}

      t1 = Time.now
      t2 = Time.now
      expect(t2 - t1).to eq(1)
    end

    it 'continues to work after travel_back with block' do
      travel_back {}

      t1 = Time.now
      t2 = Time.now
      expect(t2 - t1).to eq(1)
    end
  end
end
