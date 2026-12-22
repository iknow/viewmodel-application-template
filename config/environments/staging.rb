# frozen_string_literal: true

# Staging environment should be identical to production in everything except
# external resource configuration.
require_relative './production.rb'

# We'd like to show mailer previews on branch servers, which requires FactoryBot
# to construct fake data.
require 'factory_bot'

Rails.application.config.action_mailer.show_previews = true

Rails.application.config.after_initialize do
  FactoryBot.find_definitions
end

# these only show up when log level is set to debug
Rails.application.configure do
  # Highlight code that triggered database queries in logs.
  config.active_record.verbose_query_logs = true

  # Highlight code that enqueued background job in logs.
  config.active_job.verbose_enqueue_logs = true
end
