# frozen_string_literal: true

module SuresyncItem::Provided
  extend ActiveSupport::Concern

  def suresync_provider
    Provider::Suresync.new
  end
end
