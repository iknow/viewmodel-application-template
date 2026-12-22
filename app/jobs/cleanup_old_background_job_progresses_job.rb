# frozen_string_literal: true

class CleanupOldBackgroundJobProgressesJob < ApplicationJob
  queue_as :default
  include GoodJob::ActiveJobExtensions::Concurrency

  good_job_control_concurrency_with(
    total_limit: 1,
    key: 'CleanupOldBackgroundJobProgresses',
  )

  def perform
    BackgroundJobService.new(RequestContext.internal).cleanup_old_job_progresses(older_than: 2.weeks.ago)
  end
end
