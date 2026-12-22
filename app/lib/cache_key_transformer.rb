# frozen_string_literal: true

# Wraps access to an iknow_cache cache to encapsulate the construction and
# elimination of the cache key structures. If not explicitly defined with the
# `to_key` and `from_key` functions, the mapping defaults to an array of the key
# structure's positional parameters, or, for keys with only one element, that
# element directly.
class CacheKeyTransformer
  def initialize(cache, to_key: nil, from_key: nil)
    @cache = cache
    @singleton_key = cache.key.members.count == 1
    @to_key = to_key
    @from_key = from_key
  end

  def read(user_key)
    @cache.read(to_key(user_key))
  end

  def write(user_key, value, **options)
    @cache.write(to_key(user_key), value, **options)
  end

  def read_multi(user_keys)
    keys = user_keys.map { |u| to_key(u) }
    results = @cache.read_multi(keys)
    results.transform_keys { |k| from_key(k) }
  end

  def write_multi(user_values, **options)
    values = user_values.transform_keys { |k| to_key(k) }
    @cache.write_multi(values, **options)
  end

  def fetch_multi(user_keys, **write_options)
    user_results = read_multi(user_keys)

    missing_user_keys = user_keys - user_results.keys

    if missing_user_keys.present?
      loaded_user_results = yield(missing_user_keys)
      user_results.merge!(loaded_user_results)

      write_multi(loaded_user_results, **write_options)
    end

    user_results
  end

  def to_key(user_key)
    if @to_key
      @to_key.(@cache, user_key)
    elsif @singleton_key
      @cache.key.new(user_key)
    else
      @cache.key.new(*user_key)
    end
  end

  def from_key(key)
    if @from_key
      @from_key.(key)
    elsif @singleton_key
      key.first
    else
      key.to_a
    end
  end
end
