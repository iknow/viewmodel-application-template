# frozen_string_literal: true

# rubocop:disable Rails/TimeZone

module MonotonicTimeHelper
  extend ActiveSupport::Concern

  included do
    include ActiveSupport::Testing::TimeHelpers
  end

  def before_setup
    super

    return if @__without_monotonic_time

    now = Time.now

    get_now = ->() { now += 1.second }

    stubs = simple_stubs
    stubs.stub_object(Time, :now, &get_now)

    stubs.stub_object(Time, :new) do |*args, **options|
      if args.empty? && options.empty?
        at(get_now.call)
      else
        stub = stubs.stubbing(Time, :new)
        Time.send(stub.original_method, *args, **options)
      end
    end

    stubs.stub_object(Date, :today) { jd(get_now.call.to_date.jd) }

    stubs.stub_object(DateTime, :now) do
      n = get_now.call
      jd(n.to_date.jd, n.hour, n.min, n.sec, Rational(n.utc_offset, 86400))
    end
  end

  def without_monotonic_time!
    @__without_monotonic_time = true
    simple_stubs.unstub_all!
  end
end
