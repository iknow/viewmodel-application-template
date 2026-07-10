# frozen_string_literal: true

if ENV.has_key?('WEB_CONCURRENCY')
  warn 'Using WEB_CONCURRENCY value from environment'
else
  ENV['WEB_CONCURRENCY'] = '0'
  warn 'Setting WEB_CONCURRENCY to development default'
end

path = File.join(File.dirname(__FILE__), '..', 'puma.rb')
instance_eval(File.read(path), path, 1)
