# frozen_string_literal: true

class CleanChewyJournalJob < ApplicationJob
  queue_as :default
  include GoodJob::ActiveJobExtensions::Concurrency

  good_job_control_concurrency_with(
    total_limit: 1,
    key: 'CleanChewyJournal',
  )

  def perform
    Chewy::Stash::Journal.clean(1.day.ago)
  end
end
