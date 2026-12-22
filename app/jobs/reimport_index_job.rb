# frozen_string_literal: true

# Reimport everything in a Chewy index
class ReimportIndexJob < ApplicationJob
  queue_as :background_default
  include GoodJob::ActiveJobExtensions::Concurrency

  # Since this reimports everything, all jobs with the same index will be
  # equivalent so we only allow there to be one unfinished job to avoid
  # duplicate work
  good_job_control_concurrency_with(
    total_limit: 1,
    key: -> { "ReimportIndex-#{arguments.first}" },
  )

  # Give up after trying for two months
  retry_on(
    Faraday::TimeoutError,
    Faraday::ConnectionFailed,
    Elasticsearch::Transport::Transport::ServerError,
    wait: :polynomially_longer,
    attempts: 50,
  ) do |job, err|
    job.final_error_handler(err)
  end

  NOTIFY_AFTER_RETRIES = 3

  def perform(index_class_name)
    index_class = index_class_name.constantize
    index_class.import!
  rescue StandardError => e
    if executions > NOTIFY_AFTER_RETRIES
      report_error(e)
    end
    raise
  end
end
