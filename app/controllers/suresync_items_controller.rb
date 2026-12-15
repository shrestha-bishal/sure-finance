d# frozen_string_literal: true

class SuresyncItemsController < ProviderItemsController
  def create
    attributes = params.require(:suresync_item).permit(:name, :setup_token)
    setup_token = attributes[:setup_token]
    return render_provider_panel("suresync", alert: t("suresync_items.create.blank_token")) if setup_token.blank?

    provider = Provider::Suresync.new
    provider.validate_setup_token!(setup_token)
    access_url = provider.claim_access_url(setup_token)

    item = Current.family.suresync_items.create!(
      name: attributes[:name].presence || t("suresync_items.default_connection_name"),
      access_url: access_url
    )
    item.sync_later
    redirect_to accounts_path, notice: t("suresync_items.create.success"), status: :see_other
  rescue Provider::Simplefin::SimplefinError, ArgumentError, URI::InvalidURIError => e
    Rails.logger.warn("Sure Sync connection could not be created: #{e.class} - #{e.message}")
    render_provider_panel("suresync", alert: t("suresync_items.create.failed"))
  end

  def update
    attributes = params.require(:suresync_item).permit(:name, :setup_token)
    setup_token = attributes[:setup_token]
    return render_provider_panel("suresync", alert: t("suresync_items.create.blank_token")) if setup_token.blank?

    provider = Provider::Suresync.new
    provider.validate_setup_token!(setup_token)
    access_url = provider.claim_access_url(setup_token)
    updated = account_flow_class.update_item_with_cache_expiration(
      @item,
      family: Current.family,
      attributes: { name: attributes[:name], access_url: access_url, status: :good }
    )
    return render_provider_panel("suresync", alert: @item.errors.full_messages.join(", ")) unless updated

    @item.sync_later
    render_provider_panel("suresync", notice: t("suresync_items.update.success"))
  rescue Provider::Simplefin::SimplefinError, ArgumentError, URI::InvalidURIError => e
    Rails.logger.warn("Sure Sync connection could not be updated: #{e.class} - #{e.message}")
    render_provider_panel("suresync", alert: t("suresync_items.update.failed"))
  end
end
