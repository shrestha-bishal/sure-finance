# frozen_string_literal: true

module SuresyncItemsHelper
  def suresync_account_options(accounts)
    accounts.map do |account|
      data = account.with_indifferent_access
      organization = data.dig(:org, :name)
      metadata = [ organization, data[:currency] ].compact_blank.join(" • ")
      ProviderItem::AccountSelectionComponent::Option.new(
        id: data[:id],
        name: data[:name],
        metadata: metadata
      )
    end
  end

  def suresync_account_setup_defaults(accounts)
    accounts.to_h do |account|
      [ account.id, { account_type: "skip", depository_subtype: "" } ]
    end
  end
end
