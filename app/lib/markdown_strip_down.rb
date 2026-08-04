# frozen_string_literal: true

require 'redcarpet/render_strip'

class MarkdownStripDown < Redcarpet::Render::StripDown
  # Extend StripDown to additionally strip our custom markdown extensions
  # including Ruby text and tagged alternate selection.

  RUBY = /{([^\n}{|]+)\|([^\n}{|]+)}/
  ALTERNATIVE = /{{(?<type>[a-z]+):(?<text>[^\n|}{]+)\|(?<alt>[^\n|}{]+)}}/

  attr_reader :selected_alternates

  def initialize(select_alternate_text: [])
    @selected_alternates = select_alternate_text.to_set(&:to_s)
    super()
  end

  def preprocess(document)
    document = document.dup

    document.gsub!(ALTERNATIVE) do
      type = Regexp.last_match(:type)

      if selected_alternates.include?(type)
        Regexp.last_match(:alt)
      else
        Regexp.last_match(:text)
      end
    end

    if selected_alternates.include?('ruby')
      document.gsub!(RUBY, '\2')
    else
      document.gsub!(RUBY, '\1')
    end

    document
  end

  # Remove trailing newline
  def postprocess(document)
    document.tap(&:strip!)
  end
end
