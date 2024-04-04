# frozen_string_literal: true

class Middleware::VaryViewmodelVersions
  HEADER = 'X-ViewModel-Versions'

  def initialize(app)
    @app = app
  end

  def call(env)
    @app.call(env).tap do |_status, headers, _body|
      existing_vary = headers['Vary']
      if existing_vary.nil?
        headers['Vary'] = HEADER
      elsif existing_vary.is_a?(Array)
        headers['Vary'].push(HEADER)
      else # it's a string
        headers['Vary'] = "#{existing_vary},#{HEADER}"
      end
    end
  end
end
