module Api
  module V1
    module Wallets
      class TransactionsController < BaseController
        before_action :set_wallet

        # POST /api/v1/wallets/:wallet_id/transactions
        # Send Bitcoin
        def create
          unless params[:to_address].present? && params[:amount].present?
            return render_error('to_address and amount are required', status: :bad_request)
          end

          transaction_service = TransactionService.new(@wallet)

          transaction = transaction_service.send_bitcoin(
            to_address: params[:to_address],
            amount: BigDecimal(params[:amount].to_s),
            fee_rate: params[:fee_rate]&.to_f
          )

          render_success({
            id: transaction.id,
            txid: transaction.txid,
            to_address: params[:to_address],
            amount: format_btc(transaction.amount),
            status: transaction.status,
            confirmations: transaction.confirmations,
            created_at: transaction.created_at
          }, status: :created)
        rescue TransactionService::InsufficientFundsError => e
          render_error(e.message, status: :unprocessable_entity)
        rescue TransactionService::InvalidAddressError => e
          render_error(e.message, status: :bad_request)
        rescue => e
          render_error("Transaction failed: #{e.message}", status: :unprocessable_entity)
        end

        # GET /api/v1/wallets/:wallet_id/transactions
        # List transactions
        def index
          transaction_service = TransactionService.new(@wallet)

          transactions = transaction_service.transaction_history(
            direction: params[:direction],
            limit: params[:limit]&.to_i || 50
          )

          render_success({
            transactions: transactions.map do |tx|
              {
                id: tx.id,
                txid: tx.txid,
                direction: tx.direction,
                amount: format_btc(tx.amount),
                confirmations: tx.confirmations,
                status: tx.status,
                block_height: tx.block_height,
                created_at: tx.created_at
              }
            end
          })
        end

        # GET /api/v1/wallets/:wallet_id/transactions/:id
        # Show transaction details
        def show
          transaction = @wallet.transactions.find(params[:id])

          render_success({
            id: transaction.id,
            txid: transaction.txid,
            direction: transaction.direction,
            amount: format_btc(transaction.amount),
            confirmations: transaction.confirmations,
            status: transaction.status,
            block_height: transaction.block_height,
            address: transaction.address.address,
            spent: transaction.spent,
            vout: transaction.vout,
            created_at: transaction.created_at,
            updated_at: transaction.updated_at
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
