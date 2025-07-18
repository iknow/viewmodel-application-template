# frozen_string_literal: true

class ViewModelScriptHelper
  class << self
    include ViewModelTestUtils

    def default_serialize_context(viewmodel_class)
      viewmodel_class.new_serialize_context(
        request_context: RequestContext.internal,
        access_control:  ViewModel::AccessControl::ReadOnly.new)
    end

    def default_deserialize_context(viewmodel_class)
      viewmodel_class.new_deserialize_context(
        request_context: RequestContext.internal,
        access_control:  ViewModel::AccessControl::Open.new)
    end

    def class_for_viewmodel(viewmodel)
      Array.wrap(viewmodel).first.class
    end

    def serialize_to_hash_with_refs(viewmodel, serialize_context: default_serialize_context(class_for_viewmodel(viewmodel)))
      super(viewmodel, serialize_context:)
    end

    def serialize_to_new_hash_with_refs(viewmodel, id: nil, serialize_context: default_serialize_context(class_for_viewmodel(viewmodel)))
      super(viewmodel, id:, serialize_context:)
    end

    def serialize_to_new_hash(viewmodel, id: nil, serialize_context: default_serialize_context(class_for_viewmodel(viewmodel)))
      super(viewmodel, id:, serialize_context:)
    end
  end
end
