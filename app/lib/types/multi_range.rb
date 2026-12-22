# frozen_string_literal: true

class Types::MultiRange < ActiveRecord::Type::Value
  def initialize(item_type)
    super()

    @item_type = item_type
  end

  def serialize(value)
    return nil if value.nil?

    elements = value.map do |x|
      "[\"#{@item_type.serialize(x.begin)}\",\"#{@item_type.serialize(x.end)}\"#{x.exclude_end? ? ')' : ']'}"
    end
    "{#{elements.join(',')}}"
  end

  def deserialize(value)
    return nil if value.nil?
    return [] if value == '{}'

    value.scan(/\{*(\[|\()(.*?)?,(.*?)?(\]|\))/).map do |x|
      left = x[1]
      right = x[2]
      exclude_right = x[3] == ')'
      Range.new(@item_type.deserialize(left), @item_type.deserialize(right), exclude_right)
    end
  end
end
