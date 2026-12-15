# frozen_string_literal: true

class SuresyncAccount::Processor
  include CurrencyNormalizable

  def initialize(provider_account)
    @provider_account = provider_account
  end

  def process
    account = @provider_account.current_account
    return unless account

    update_balance(account)
    Array(@provider_account.raw_transactions_payload).each do |raw_transaction|
      process_transaction(account, raw_transaction.with_indifferent_access)
    end
  end

  private

    def update_balance(account)
      balance = @provider_account.current_balance
      return if balance.nil?

      balance = -balance if account.accountable_type == "CreditCard"
      balance = balance.abs if account.accountable_type == "Loan"
      account.update!(balance: balance, cash_balance: balance, currency: @provider_account.currency)
    end

    def process_transaction(account, data)
      id = data[:id].presence
      raise ArgumentError, "Sure Sync transaction is missing id" unless id

      posted_value = data[:posted]
      posted = unless posted_value == 0 || posted_value == "0"
        Simplefin::DateUtils.parse_provider_date(posted_value)
      end
      transacted = Simplefin::DateUtils.parse_provider_date(data[:transacted_at])
      date = posted || transacted
      raise ArgumentError, "Sure Sync transaction #{id} is missing a valid date" unless date

      extra = {
        "suresync" => {
          "pending" => ActiveModel::Type::Boolean.new.cast(data[:pending]),
          "payee" => data[:payee],
          "memo" => data[:memo],
          "description" => data[:description]
        }.compact
      }

      Account::ProviderImportAdapter.new(account).import_transaction(
        external_id: "suresync_#{id}",
        amount: -BigDecimal(data[:amount].to_s),
        currency: parse_currency(data[:currency]) || @provider_account.currency,
        date: date,
        name: data[:payee].presence || data[:description].presence || data[:memo].presence || I18n.t("transactions.unknown_name"),
        source: "suresync",
        extra: extra,
        replace_extra_namespaces: [ "suresync" ]
      )
    rescue ArgumentError => e
      Rails.logger.error("Sure Sync transaction import failed for account #{@provider_account.id}: #{e.message}")
      raise
    end

    def log_invalid_currency(currency_value)
      Rails.logger.warn("Invalid currency code '#{currency_value}' in Sure Sync transaction, using account currency")
    end
end
