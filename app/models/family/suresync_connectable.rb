# frozen_string_literal: true

module Family::SuresyncConnectable
  extend ActiveSupport::Concern

  included do
    has_many :suresync_items, dependent: :destroy
  end

  def can_connect_suresync?
    true
  end
end
