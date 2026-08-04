# frozen_string_literal: true

class MissingFilterError < ViewModel::AbstractError
  status 400
  code 'Request.MissingFilter'

  def initialize(filter_names, all:)
    super()
    @filter_names = filter_names
    @all = all
  end

  def detail
    message =
      if @all
        'The following required filter parameter(s) not provided: '
      else
        'At least one required filter parameter must be provided: '
      end

    message + @filter_names.inspect
  end

  def meta
    {
      required: @filter_names,
      all: @all,
    }
  end
end
