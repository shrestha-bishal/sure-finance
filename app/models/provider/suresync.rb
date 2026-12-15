# frozen_string_literal: true

class Provider::Suresync
  def initialize
    @simplefin = Provider::Simplefin.new
  end

  def validate_setup_token!(setup_token)
    @simplefin.validate_setup_token!(setup_token)
  end

  def claim_access_url(setup_token)
    @simplefin.claim_access_url(setup_token)
  end

  def get_accounts(access_url, start_date: nil, end_date: nil)
    @simplefin.get_accounts(access_url, start_date: start_date, end_date: end_date)
  end
end
