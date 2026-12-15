# frozen_string_literal: true

class SuresyncAccount < ProviderAccount
  include CurrencyNormalizable, Encryptable

  if encryption_ready?
    encrypts :raw_payload
    encrypts :raw_transactions_payload
  end

  belongs_to :suresync_item

  validates :name, :currency, presence: true
  validates :account_id, uniqueness: { scope: :suresync_item_id, allow_nil: true }

  def self.name_for(account_data)
    account_data.with_indifferent_access[:name]
  end

  def self.currency_for(account_data)
    account_data.with_indifferent_access[:currency].presence || "USD"
  end

  def self.default_accountable_attributes(_accountable_type)
    {}
  end

  def upsert_suresync_snapshot!(account_snapshot)
    snapshot = account_snapshot.with_indifferent_access
    assign_attributes(
      account_id: snapshot[:id].to_s,
      name: snapshot[:name],
      currency: parse_currency(snapshot[:currency]) || parse_currency(currency) || "USD",
      current_balance: decimal_value(snapshot[:balance]),
      account_type: snapshot[:type],
      account_status: snapshot[:status],
      institution_metadata: snapshot[:org].to_h.deep_stringify_keys,
      raw_payload: account_snapshot,
      raw_transactions_payload: Array(snapshot[:transactions])
    )
    save!
  end

  private

    def decimal_value(value)
      return if value.nil?

      BigDecimal(value.to_s)
    rescue ArgumentError
      Rails.logger.warn("Sure Sync returned an invalid balance for account #{account_id}")
      nil
    end

    def log_invalid_currency(currency_value)
      Rails.logger.warn("Invalid currency code '#{currency_value}' for Sure Sync account #{account_id}, defaulting to USD")
    end
end
