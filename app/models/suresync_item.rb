# frozen_string_literal: true

class SuresyncItem < ProviderItem
  include SuresyncItem::Provided, Encryptable, DestroyableLater

  enum :status, { good: "good", requires_update: "requires_update" }, default: :good

  attr_accessor :setup_token

  if encryption_ready?
    encrypts :access_url, deterministic: true
    encrypts :raw_payload
  end

  validates :name, :access_url, presence: true

  belongs_to :family
  has_one_attached :logo, dependent: :purge_later
  has_many :suresync_accounts, dependent: :destroy
  has_many :accounts, through: :suresync_accounts

  scope :active, -> { where(scheduled_for_deletion: false) }
  scope :syncable, -> { active }
  scope :ordered, -> { order(created_at: :desc) }
  scope :with_credentials, -> { where.not(access_url: [ nil, "" ]) }

  def credentials_configured?
    access_url.present?
  end

  def import_latest_suresync_data(sync_start_date: nil)
    SuresyncItem::Importer.new(self).import(sync_start_date: sync_start_date)
  end

  def process_accounts
    suresync_accounts.joins(account_provider: :account).merge(Account.visible)
                    .includes(account_provider: :account).find_each.filter_map do |provider_account|
      begin
        SuresyncAccount::Processor.new(provider_account).process
        { suresync_account_id: provider_account.id, success: true }
      rescue StandardError => e
        Rails.logger.error("SuresyncItem #{id} - Failed to process account #{provider_account.id}: #{e.class} - #{e.message}")
        { suresync_account_id: provider_account.id, success: false, error: e.message }
      end
    end
  end

  def schedule_account_syncs(parent_sync: nil, window_start_date: nil, window_end_date: nil)
    accounts.visible.filter_map do |account|
      begin
        account.sync_later(parent_sync: parent_sync, window_start_date: window_start_date, window_end_date: window_end_date)
        { account_id: account.id, success: true }
      rescue StandardError => e
        Rails.logger.error("SuresyncItem #{id} - Failed to schedule account #{account.id}: #{e.class} - #{e.message}")
        { account_id: account.id, success: false, error: e.message }
      end
    end
  end

  def linked_accounts_count
    suresync_accounts.joins(:account_provider).count
  end

  def unlinked_accounts_count
    suresync_accounts.left_joins(:account_provider).where(account_providers: { id: nil }).count
  end

  def total_accounts_count
    suresync_accounts.count
  end

  def sync_status_summary
    if total_accounts_count.zero?
      I18n.t("suresync_items.suresync_item.sync_status.no_accounts")
    elsif unlinked_accounts_count.zero?
      I18n.t("suresync_items.suresync_item.sync_status.synced", count: linked_accounts_count)
    else
      I18n.t(
        "suresync_items.suresync_item.sync_status.partial_setup",
        linked: linked_accounts_count,
        unlinked: unlinked_accounts_count
      )
    end
  end

  def connected_institutions
    suresync_accounts.filter_map do |provider_account|
      metadata = provider_account.institution_metadata
      metadata if metadata.present? && (metadata["name"].present? || metadata["institution_name"].present?)
    end.uniq { |metadata| metadata["name"] || metadata["institution_name"] }
  end

  def institution_summary
    institutions = connected_institutions
    return name if institutions.empty?
    return institutions.first["name"] || institutions.first["institution_name"] if institutions.one?

    I18n.t("suresync_items.suresync_item.institutions_count", count: institutions.size)
  end
end
