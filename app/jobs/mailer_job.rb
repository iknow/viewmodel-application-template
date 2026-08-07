# frozen_string_literal: true

class MailerJob < ActionMailer::MailDeliveryJob
  include JobErrorReporting

  # 7 attempts for a total waiting time of 20:03, which is fairly close to our
  # previous Sidekiq configuration, made up out of waits of [6, 17, 57, 152,
  # 333, 638] seconds.
  retry_on(
    StandardError,
    wait: ->(executions) { (executions**3.6) + 5 },
    attempts: 7,
  ) do |job, err|
    # On exhausting retries, give up and notify Honeybadger
    job.final_error_handler(err)
  end
end
