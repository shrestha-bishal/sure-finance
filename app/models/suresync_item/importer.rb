# frozen_string_literal: true

class SuresyncItem::Importer
  def initialize(item)
    @item = item
  end

  def import(sync_start_date: nil)
    start_date = sync_start_date || @item.sync_start_date
    payload = @item.suresync_provider.get_accounts(@item.access_url, start_date: start_date)
    accounts = Array(payload[:accounts])

    @item.update!(raw_payload: payload)
    accounts_failed = 0
    accounts.each do |account_data|
      account_id = nil
      begin
        account_data = account_data.with_indifferent_access
        account_id = account_data[:id]
        next if account_data[:id].blank? || account_data[:name].blank?

        provider_account = @item.suresync_accounts.find_or_initialize_by(account_id: account_data[:id].to_s)
        provider_account.upsert_suresync_snapshot!(account_data)
      rescue StandardError => e
        accounts_failed += 1
        Rails.logger.error("SuresyncItem::Importer - Failed to import account #{account_id}: #{e.class} - #{e.message}")
        DebugLogEntry.capture(
          category: "provider_sync_error",
          level: "error",
          message: "Failed to import a Sure Sync account",
          source: self.class.name,
          provider_key: "suresync",
          family: @item.family,
          metadata: { suresync_item_id: @item.id, account_id: account_id, error_class: e.class.name }
        )
      end
    end

    return { success: true } if accounts_failed.zero?

    { success: false, accounts_failed: accounts_failed }
  end
end
