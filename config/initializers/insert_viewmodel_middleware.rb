# frozen_string_literal: true

require 'middleware/json_error_handler'
require 'middleware/multipart_upload'
require 'middleware/vary_viewmodel_versions'

Rails.application.config.middleware.use Middleware::JsonErrorHandler
Rails.application.config.middleware.use Middleware::MultipartUpload
Rails.application.config.middleware.use Middleware::VaryViewmodelVersions
