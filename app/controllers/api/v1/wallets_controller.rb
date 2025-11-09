module Api
  module V1
    class WalletsController < BaseController
      before_action :set_wallet, only: [:show, :balance, :recover]

      # POST /api/v1/wallets
      # Create a new wallet
      def create
        wallet_service = WalletService.new

        result = wallet_service.create_wallet(
          name: params[:name] || "Wallet #{Time.current.to_i}",
          words: params[:words]&.to_i || 12
        )

        render_success({
          id: result[:wallet].id,
          name: result[:wallet].name,
          mnemonic: result[:mnemonic],
          master_public_key: result[:wallet].master_public_key,
          created_at: result[:wallet].created_at,
          warning: 'IMPORTANT: Save this mnemonic phrase securely. It will not be shown again.'
        }, status: :created)
      rescue => e
        render_error("Failed to create wallet: #{e.message}", status: :unprocessable_entity)
      end

      # GET /api/v1/wallets
      # List all wallets
      def index
        wallets = Wallet.all.order(created_at: :desc)

        render_success({
          wallets: wallets.map do |wallet|
            {
              id: wallet.id,
              name: wallet.name,
              master_public_key: wallet.master_public_key,
              address_count: wallet.addresses.count,
              created_at: wallet.created_at
            }
          end
        })
      end

      # GET /api/v1/wallets/:id
      # Show wallet details
      def show
        render_success({
          id: @wallet.id,
          name: @wallet.name,
          master_public_key: @wallet.master_public_key,
          address_count: @wallet.addresses.count,
          transaction_count: @wallet.transactions.count,
          created_at: @wallet.created_at
        })
      end

      # GET /api/v1/wallets/:id/balance
      # Get wallet balance
      def balance
        wallet_service = WalletService.new
        balance_info = wallet_service.calculate_balance(@wallet)

        render_success({
          wallet_id: @wallet.id,
          confirmed_balance: format_btc(balance_info[:confirmed]),
          unconfirmed_balance: format_btc(balance_info[:unconfirmed]),
          total_balance: format_btc(balance_info[:total]),
          currency: 'BTC'
        })
      end

      # POST /api/v1/wallets/:id/recover
      # Recover wallet using mnemonic
      def recover
        unless params[:mnemonic].present?
          return render_error('Mnemonic is required', status: :bad_request)
        end

        wallet_service = WalletService.new
        result = wallet_service.recover_wallet(@wallet, params[:mnemonic])

        render_success({
          message: 'Wallet recovered successfully',
          addresses_found: result[:addresses_found],
          balance: format_btc(result[:balance])
        })
      rescue WalletService::InvalidMnemonicError => e
        render_error(e.message, status: :unauthorized)
      rescue => e
        render_error("Recovery failed: #{e.message}", status: :unprocessable_entity)
      end

      private

      def set_wallet
        @wallet = Wallet.find(params[:id])
      end

      def format_btc(amount)
        sprintf('%.8f', amount || 0)
      end
    end
  end
end
