# frozen_string_literal: true

class SuresyncItem::AccountFlow < ProviderItem::AccountFlow
  def self.cache_sensitive_params
    %i[access_url]
  end

  private

    def provider_error_class
      Provider::Simplefin::SimplefinError
    end

    def resolve_item(id)
      return credentialed_items.find_by(id: id) if id.present?

      credentialed_items.first if credentialed_items.one?
    end

    def fetch_accounts
      raise NoApiTokenError unless item&.credentials_configured?

      item.suresync_provider.get_accounts(item.access_url)[:accounts] || []
    end

    def provider_account_snapshot_changed?(provider_account, account_data)
      provider_account.raw_payload.to_h.deep_stringify_keys != account_data.to_h.deep_stringify_keys
    end

    def upsert_provider_account!(account_id, account_data)
      item.suresync_accounts.find_or_initialize_by(account_id: account_id.to_s)
          .upsert_suresync_snapshot!(account_data)
    end
end
