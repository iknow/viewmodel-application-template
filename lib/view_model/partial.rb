# frozen_string_literal: true

class ViewModel::Partial < ViewModel
  Attribute = Struct.new(:name, :serialized_name, :using, :format, :array, :required) do
    def map_value(value)
      if array
        value.map { |v| yield(v) }
      else
        yield(value)
      end
    end
  end

  class MissingRequiredAttribute < ViewModel::DeserializationError::InvalidRequest
    attr_reader :attribute

    def initialize(attribute, node)
      @attribute = attribute
      super([node])
    end

    def detail
      "Required association #{attribute} in viewmodel '#{viewmodel_class.view_name}'"
    end

    def meta
      super.merge(attribute:)
    end
  end

  class << self
    attr_reader :_structured_attributes

    def view_name = ViewModel::Registry.default_view_name(self.name)
    undef_method :view_name=

    def initialize_as_viewmodel
      super
      @_structured_attributes = []
    end

    def attribute(name, as: nil, using: nil, format: nil, array: false, required: true)
      serialized_name = (as || name).to_s

      unless name.is_a?(Symbol)
        raise ArgumentError.new('ViewModel attributes must be symbols')
      end

      if using && format
        raise ArgumentError.new("Only one of ':using' and ':format' may be specified")
      end

      if using.nil? && format.nil?
        format = ParamSerializers::String
      end

      if format && !format.respond_to?(:dump) && !format.respond_to?(:load)
        raise ArgumentError.new("Invalid 'format:' serializer: must respond to :dump and :load")
      end

      attribute = Attribute.new(name, serialized_name, using, format, array, required)
      _attributes << name # ViewModel compatibility
      _structured_attributes << attribute

      attr_accessor name

      define_method("deserialize_#{name}") do |serialized_value, references:, deserialize_context: self.class.new_deserialize_context|
        _deserialize_attribute(attribute, serialized_value, references:, deserialize_context:)
      end
    end

    def deserialize_members_from_view(viewmodel, view_hash, references:, deserialize_context:)
      ViewModel::Callbacks.wrap_deserialize(viewmodel, deserialize_context:) do |hook_control|
        _structured_attributes.each do |attribute|
          unless view_hash.has_key?(attribute.serialized_name)
            if attribute.required
              raise MissingRequiredAttribute.new(attribute.serialized_name, viewmodel.blame_reference)
            else
              next
            end
          end

          viewmodel.public_send("deserialize_#{attribute.name}",
                                view_hash[attribute.serialized_name],
                                references:,
                                deserialize_context:)
        end

        deserialize_context.run_callback(ViewModel::Callbacks::Hook::BeforeValidate, viewmodel)
        viewmodel.validate!

        # More complex viewmodels can use this hook to track changes to
        # persistent backing models, and record the results. Primitive
        # viewmodels record no changes.
        if block_given?
          yield(hook_control)
        else
          hook_control.record_changes(ViewModel::Changes.new)
        end
      end
    end
  end

  def _deserialize_attribute(attribute, serialized_value, references:, deserialize_context:)
    if attribute.array && !serialized_value.nil?
      expect_type!(attribute.serialized_name, Array, serialized_value)
    end

    value =
      case
      when attribute.using
        ctx = self.context_for_child(attribute.name, context: deserialize_context)
        attribute.map_value(serialized_value) do |sv|
          attribute.using.deserialize_from_view(sv, references:, deserialize_context: ctx)
        end
      when attribute.format
        attribute.map_value(serialized_value) do |sv|
          attribute.format.load(sv)
        rescue ParamSerializers::LoadError => ex
          reason = "could not be deserialized because #{ex.message}"
          raise ViewModel::DeserializationError::Validation.new(attribute.serialized_name, reason, {}, blame_reference)
        end
      else
        serialized_value
      end

    self.public_send("#{attribute.name}=", value)
  end

  # Helper for type-checking input in hand-rolled deserialization: raises
  # DeserializationError unless the serialized value is of the provided type.
  def expect_type!(attribute_name, type, serialized_value)
    unless serialized_value.is_a?(type)
      raise ViewModel::DeserializationError::InvalidAttributeType.new(attribute_name,
                                                                      type.name,
                                                                      serialized_value.class.name,
                                                                      blame_reference)
    end
  end
end
