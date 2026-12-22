# frozen_string_literal: true

class DurationHelper
  # Return a seconds value as an hours/minutes/seconds
  # ActiveSupport::Duration
  def self.from_seconds(seconds)
    return 0.seconds if seconds.zero?

    minutes, seconds = seconds.divmod(60)
    hours, minutes = minutes.divmod(60)

    parts = [
      ActiveSupport::Duration.hours(hours),
      ActiveSupport::Duration.minutes(minutes),
      ActiveSupport::Duration.seconds(seconds),
    ]

    parts.reject(&:zero?).sum
  end

  # Return the elapsed duration between two timestamps according to calendar
  # arithmetic as an ActiveSupport::Duration
  def self.elapsed_duration(from_time, to_time)
    from_time, to_time = [from_time, to_time].minmax

    parts = { years: 0, months: 0, days: 0, seconds: 0 }
    cursor = from_time

    # Step each variable length unit in turn until it exceeds to_time
    while cursor.advance(years: parts[:years] + 1) <= to_time
      parts[:years] += 1
    end
    cursor = cursor.advance(years: parts[:years])

    while cursor.advance(months: parts[:months] + 1) <= to_time
      parts[:months] += 1
    end
    cursor = cursor.advance(months: parts[:months])

    while cursor.advance(days: parts[:days] + 1) <= to_time
      parts[:days] += 1
    end
    cursor = cursor.advance(days: parts[:days])

    # The remaining difference is seconds
    seconds = to_time - cursor
    minutes, seconds = seconds.divmod(60)
    hours, minutes = minutes.divmod(60)

    parts.merge!(hours:, minutes:, seconds:)

    total_seconds = to_time - from_time
    ActiveSupport::Duration.new(total_seconds, parts)
  end

  # Normalize an ActiveSupport::Duration. By default, normalize without crossing
  # variable-length unit boundaries. If lossy: true, fully normalize by assuming
  # days and months are fixed length.
  # quantities.
  def self.normalize(duration, lossy: false)
    value = duration.value
    parts = duration.parts

    # hour/minute/second
    if parts.include?(:seconds) && parts[:seconds] > 60
      minutes, seconds = parts[:seconds].divmod(60)
      parts[:seconds] = seconds
      parts[:minutes] ||= 0
      parts[:minutes] += minutes
    end

    if parts.include?(:minutes) && parts[:minutes] > 60
      hours, minutes = parts[:minutes].divmod(60)
      parts[:minutes] = minutes
      parts[:hours] ||= 0
      parts[:hours] += hours
    end

    # 24 hours to 1 day, if lossy
    if lossy && parts.include?(:hours) && parts[:hours] > 24
      days, hours = parts[:hours].divmod(24)
      parts[:hours] = hours
      parts[:days] ||= 0
      parts[:days] += days
    end

    # eliminate weeks
    if parts.include?(:weeks)
      weeks = parts.delete(:weeks)
      parts[:days] ||= 0
      parts[:days] += weeks * 7
    end

    # days to month, if lossy. Allow up to 31 days, distributing as months
    # following SECONDS_PER_MONTH if exceeded.
    if lossy && parts.include?(:days) && parts[:days] > 31
      months, days = parts[:days].divmod(1.month.in_days)
      # The days value may now include a fractional part
      days, fractional_days = days.divmod(1)
      parts[:days] = days
      parts[:months] ||= 0
      parts[:months] += months

      if fractional_days > 0
        # We now have a leftover value that we need to redistribute starting from seconds: recurse
        parts[:seconds] ||= 0
        parts[:seconds] += fractional_days * ActiveSupport::Duration::SECONDS_PER_DAY
        return normalize(ActiveSupport::Duration.new(value, parts), lossy: true)
      end
    end

    # year/month
    if parts.include?(:months) && parts[:months] > 12
      years, months = parts[:months].divmod(12)
      parts[:months] = months
      parts[:years] ||= 0
      parts[:years] += years
    end

    ActiveSupport::Duration.new(value, parts)
  end

  # Reconstruct a seconds value from a parts hash following the Duration rules
  def self.flatten_parts(duration)
    parts = duration.parts
    secs = 0
    secs += parts[:seconds] if parts.include?(:seconds)
    secs += parts[:minutes] * ActiveSupport::Duration::SECONDS_PER_MINUTE if parts.include?(:minutes)
    secs += parts[:hours]   * ActiveSupport::Duration::SECONDS_PER_HOUR   if parts.include?(:hours)
    secs += parts[:days]    * ActiveSupport::Duration::SECONDS_PER_DAY    if parts.include?(:days)
    secs += parts[:weeks]   * ActiveSupport::Duration::SECONDS_PER_WEEK   if parts.include?(:weeks)
    secs += parts[:months]  * ActiveSupport::Duration::SECONDS_PER_MONTH  if parts.include?(:months)
    secs += parts[:years]   * ActiveSupport::Duration::SECONDS_PER_YEAR   if parts.include?(:years)
    secs
  end
end
