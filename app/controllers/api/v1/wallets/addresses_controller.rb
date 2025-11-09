module Api
  module V1
    module Wallets
      class AddressesController < BaseController
        before_action :set_wallet

        # POST /api/v1/wallets/:wallet_id/addresses
        # Generate a new address
        def create
          address_service = AddressService.new(@wallet)

          address = address_service.generate_new_address(
            label: params[:label]
          )

          render_success({
            id: address.id,
            address: address.address,
            derivation_path: address.derivation_path,
            label: address.label,
            balance: format_btc(address.balance),
            created_at: address.created_at
          }, status: :created)
        rescue => e
          render_error("Failed to generate address: #{e.message}", status: :unprocessable_entity)
        end

        # GET /api/v1/wallets/:wallet_id/addresses
        # List all addresses for wallet
        def index
          address_service = AddressService.new(@wallet)
          addresses = address_service.list_addresses

          render_success({
            addresses: addresses.map do |address|
              {
                id: address.id,
                address: address.address,
                derivation_path: address.derivation_path,
                label: address.label,
                balance: format_btc(address.balance),
                used: address.used?,
                created_at: address.created_at
              }
            end
          })
        end

        private

        def set_wallet
          @wallet = Wallet.find(params[:wallet_id])
        end

        def format_btc(amount)
          sprintf('%.8f', amount || 0)
        end
      end
    end
  end
end
