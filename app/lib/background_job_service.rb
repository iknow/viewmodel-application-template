# frozen_string_literal: true

class BackgroundJobService < ApplicationService
  def cleanup_old_job_progresses(older_than:)
    BackgroundJobProgress
      .where(created_at: ...older_than)
      .delete_all
  end
end
