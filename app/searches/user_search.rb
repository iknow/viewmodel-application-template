# frozen_string_literal: true

class UserSearch < PostgresIndexedSearch
  def self.model_class
    User
  end

  # Most likely this needs similar deferral mechanisms in PostgresIndexedSearch
  # to match Chewy `ApplicationIndex.import!`, but for now it's only a partially
  # fleshed-out example.
  def self.import!(user_ids)
    User.connection.exec_query(<<~SQL, nil, user_ids)
      INSERT INTO user_indexes (user_id, search_index)
      SELECT users.id,
             to_tsvector(
               'english',
               users.id || ' '
                 || COALESCE(users.email, '') || ' '
                 || COALESCE(users.name, '') || ' ')
      FROM users
      WHERE users.id = $1
      GROUP BY users.id
      ON CONFLICT (user_id) DO UPDATE
      SET search_index = excluded.search_index
    SQL
  end

  def search_scope
    model_class.joins('LEFT JOIN user_indexes ON (users.id = user_indexes.user_id)')
  end

  def search_expression
    'user_indexes.search_index'
  end
end
