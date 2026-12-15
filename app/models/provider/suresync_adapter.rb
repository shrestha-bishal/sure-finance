# frozen_string_literal: true

class Provider::SuresyncAdapter < Provider::Base
  include Provider::Syncable
  include Provider::InstitutionMetadata

  Provider::Factory.register("SuresyncAccount", self)
  declares_connection key: "suresync", name: "Sure Sync", panel: true,
                      metadata: { region: "Global", kinds: %w[Bank], maturity: :beta, logo_asset: "providers/suresync.png", logo_text: "SS" },
                      lists: { settings_page: ->(items) { items.with_credentials.ordered.select(:id) } }

  def self.supported_account_types
    %w[Depository CreditCard Loan]
  end

  def self.connection_configs(family:)
    return [] unless family.can_connect_suresync?

    items = family.suresync_items.active.with_credentials.ordered
    return [ connection_config_for(nil) ] if items.empty?

    items.map { |item| connection_config_for(item) }
  end

  def self.connection_config_for(item)
    path_params = ->(extra = {}) do
      item.present? ? extra.merge(suresync_item_id: item.id) : extra
    end

    {
      key: item.present? ? "suresync_#{item.id}" : "suresync",
      name: item.present? ? item.name : "Sure Sync",
      description: item.present? ? I18n.t("suresync_items.provider_connection.description", name: item.name) : I18n.t("suresync_items.provider_connection.default_description"),
      can_connect: true,
      new_account_path: ->(accountable_type, return_to) {
        Rails.application.routes.url_helpers.select_accounts_suresync_items_path(
          path_params.call(accountable_type: accountable_type, return_to: return_to)
        )
      },
      existing_account_path: ->(account_id) {
        Rails.application.routes.url_helpers.select_existing_account_suresync_items_path(
          path_params.call(account_id: account_id)
        )
      }
    }
  end
  private_class_method :connection_config_for

  def provider_name
    "suresync"
  end

  def sync_path
    Rails.application.routes.url_helpers.sync_suresync_item_path(item)
  end

  def item
    provider_account.suresync_item
  end

  def institution_domain
    provider_account.institution_metadata&.[]("domain")
  end

  def institution_name
    provider_account.institution_metadata&.[]("name")
  end

  def institution_url
    metadata = provider_account.institution_metadata
    metadata&.[]("url") || metadata&.[]("sfin-url")
  end
end
