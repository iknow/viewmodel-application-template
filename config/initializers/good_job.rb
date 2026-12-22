# frozen_string_literal: true

Rails.application.configure do
  config.good_job.retry_on_unhandled_error = false

  # Unlike with Honeybadger's Sidekiq adapter, we don't have access to the
  # failed job here to set additional context.
  config.good_job.on_thread_error = ->(err) do
    Honeybadger.notify(err, context: { message: 'Uncaught ActiveJob error in GoodJob' })

    ViewModelLogging.log_error(err)
  end

  # Cron jobs only run in processes with GOOD_JOB_ENABLE_CRON set.
  config.good_job.cron = {
    clean_chewy_journal: {
      cron: '0 20 * * *', # 0500 JST
      class: 'CleanChewyJournalJob',
    },
    cleanup_old_background_job_progresses: {
      cron: '0 2 * * *',
      class: 'CleanupOldBackgroundJobProgressesJob',
    },
  }
end
