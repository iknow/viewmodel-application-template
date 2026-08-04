# frozen_string_literal: true

class TimeHelper
  class << self
    def timestamp_to_billing_day_utc(time, offset, timezone)
      (_, billing_day) = timestamp_to_date_and_billing_day_utc(time, offset, timezone)
      billing_day
    end

    def timestamp_to_billing_date(time, offset, timezone)
      (calendar_date, _) = timestamp_to_date_and_billing_day_utc(time, offset, timezone)
      calendar_date
    end

    def date_to_billing_day_utc(calendar_date, offset, timezone)
      raise ArgumentError.new('calendar_date must be a Date') unless calendar_date.is_a?(Date)

      day_start = billing_day_start_utc(calendar_date, offset, timezone)
      next_day_start = billing_day_start_utc(calendar_date + 1.day, offset, timezone)

      day_start ... next_day_start
    end

    # @param [Time] start_time
    # @param [ActiveSupport::Duration] recurrence_period
    # @param [Time] reference_time
    # @param [ActiveSupport::TimeZone] timezone
    def current_period(start_time, recurrence_period, reference_time, timezone)
      raise ArgumentError.new('recurrence_period must be non-zero') if recurrence_period.zero?
      return nil if reference_time < start_time

      each_period(start_time, recurrence_period, timezone) do |current|
        return current if current.cover?(reference_time)
      end
    end

    def each_period(start_time, recurrence_period, timezone)
      # TODO: This is a naive implementation that searches linearly, but is
      # probably correct.

      # We add complete numbers of periods to avoid corruption from intermediate values:
      #  (Jan 30 + 1 month) + 1 month = March 28
      #  Jan 30 + (1.month + 1.month) = March 30

      # The actual period must be determined by the user's timezone. Take daylight
      # savings time, for example, in which the day of transition is a period of
      # 23 or 25 hours.

      base = start_time.in_time_zone(timezone)
      periods = 0

      loop do
        min = base + (periods * recurrence_period)
        max = base + ((periods + 1) * recurrence_period)

        current = min.utc...max.utc
        yield current

        periods += 1
      end
    end

    private

    def timestamp_to_date_and_billing_day_utc(time, offset, timezone)
      calendar_date = time.in_time_zone(timezone).to_date
      billing_day   = date_to_billing_day_utc(calendar_date, offset, timezone)

      return [calendar_date, billing_day] if billing_day.include?(time)

      # If the lesson time doesn't fall within the billing day, we know it's in
      # the space between the calendar day and the offset billing day, and thus
      # actually falls on the previous billing day.

      calendar_date -= 1.day
      billing_day   = date_to_billing_day_utc(calendar_date, offset, timezone)

      unless billing_day.include?(time)
        raise RuntimeError.new('Computed billing day did not include timestamp')
      end

      [calendar_date, billing_day]
    end

    def billing_day_start_utc(calendar_date, offset, timezone)
      raise ArgumentError.new('calendar_date must be a Date') unless calendar_date.is_a?(Date)

      (hour, min, sec) = offset_clock_face_time(offset)
      time             = day_start_local(calendar_date, timezone) + offset

      # If advancing by the interval resulted in a different clock-face time, then
      # it can only be because of a DST spring-forward transition. The desired
      # time in this case is the start of that transition.

      if time.hour != hour || time.min != min || time.sec != sec
        period    = timezone.period_for(time)
        timestamp = period.start_transition.local_start_at

        time = ActiveSupport::TimeZone[timezone].at(timestamp.value)
      end

      time.utc
    end

    def offset_clock_face_time(offset)
      seconds          = offset.to_i
      minutes, seconds = seconds.divmod(60)
      hours, minutes   = minutes.divmod(60)

      [hours, minutes, seconds]
    end

    def day_start_local(date, timezone)
      # We assume we can always construct midnight. If we can't, tzinfo will
      # throw. (Note that daily_reset_timezone is tzinfo, not activesupport.
      # Activesupport explicitly disables throwing by requesting disambiguation
      # from tzinfo by default).
      timestamp = timezone.local_timestamp(date.year, date.month, date.day)

      # Convert the TZInfo::TimestampWithOffset to a more friendly
      # ActiveSupport::TimeWithZone.
      ActiveSupport::TimeZone[timezone].at(timestamp.value)
    end
  end
end
