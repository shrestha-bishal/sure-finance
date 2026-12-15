# frozen_string_literal: true

require "test_helper"

class SuresyncItemTest < ActiveSupport::TestCase
  setup do
    @item = SuresyncItem.create!(
      family: families(:dylan_family),
      name: "Home server",
      access_url: "https://sure-sync.example/simplefin"
    )
  end

  test "declares a separate provider connection and family association" do
    assert_equal "suresync", SuresyncItem.provider_key
    assert_includes families(:dylan_family).suresync_items, @item
    assert Provider::Factory.panel_declarations.any? { |panel| panel[:key] == "suresync" }
  end

  test "imports Sure Sync accounts into its own provider account table" do
    provider = mock
    provider.expects(:get_accounts).with(@item.access_url, start_date: nil).returns(
      accounts: [
        {
          id: "checking-1",
          name: "Checking",
          currency: "AUD",
          balance: "1064.70",
          org: { name: "Example Bank" },
          transactions: [ { id: "txn-1", amount: "-12.50" } ]
        }
      ]
    )
    @item.stubs(:suresync_provider).returns(provider)

    result = @item.import_latest_suresync_data
    account = @item.suresync_accounts.find_by!(account_id: "checking-1")

    assert_equal({ success: true }, result)
    assert_equal "Checking", account.name
    assert_equal "AUD", account.currency
    assert_equal BigDecimal("1064.70"), account.current_balance
    assert_equal "txn-1", account.raw_transactions_payload.first["id"]
    assert_equal "Example Bank", account.institution_metadata["name"]
  end

  test "processes transactions with a Sure Sync source distinct from SimpleFIN" do
    provider_account = @item.suresync_accounts.create!(
      account_id: "checking-2",
      name: "Checking",
      currency: "USD",
      current_balance: 100,
      raw_transactions_payload: [
        {
          id: "txn-distinct",
          posted: Time.utc(2025, 1, 15, 12).to_i,
          amount: "-4.50",
          description: "Coffee"
        }
      ]
    )
    account = accounts(:depository)
    AccountProvider.create!(account: account, provider: provider_account)

    SuresyncAccount::Processor.new(provider_account).process

    entry = account.entries.find_by!(external_id: "suresync_txn-distinct", source: "suresync")
    assert_equal BigDecimal("4.50"), entry.amount
    assert_equal Date.new(2025, 1, 15), entry.date
    assert_equal "Coffee", entry.name
    assert_nil account.entries.find_by(external_id: "suresync_txn-distinct", source: "simplefin")
  end
end
