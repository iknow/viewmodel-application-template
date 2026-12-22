# frozen_string_literal: true

# Ensure that ES gem uses Typhoeus transport
require 'typhoeus'
require 'faraday/typhoeus'

Chewy.settings = ElasticsearchConfig.chewy_settings
