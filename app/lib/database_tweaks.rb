# frozen_string_literal: true

class DatabaseTweaks
  # Using this is always worse than ensuring that Postgres has adequate
  # statistics to analyze the query and select the right index on its own. Every
  # time we use this, it's because we tried to construct appropriate statistics
  # and despite significant effort still failed.
  def self.with_disabled_seqscan(conn = ActiveRecord::Base.connection, &)
    scope = conn.transaction_open? ? 'LOCAL' : 'SESSION'
    original_value = conn.select_value('SHOW enable_seqscan')
    conn.execute("SET #{scope} enable_seqscan = false")
    yield
  ensure
    begin
      conn.execute("SET #{scope} enable_seqscan = #{conn.quote(original_value)}")
    rescue ActiveRecord::StatementInvalid => e
      raise unless e.cause.is_a?(PG::InFailedSqlTransaction)
    end
  end
end
