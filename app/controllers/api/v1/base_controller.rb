module Api
  module V1
    class BaseController < ActionController::API
      # Base controller for all API v1 endpoints

      rescue_from ActiveRecord::RecordNotFound, with: :not_found
      rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_entity
      rescue_from ActionController::ParameterMissing, with: :bad_request

      private

      def not_found(exception)
        render json: { error: 'Resource not found', message: exception.message }, status: :not_found
      end

      def unprocessable_entity(exception)
        render json: { error: 'Validation failed', details: exception.record.errors }, status: :unprocessable_entity
      end

      def bad_request(exception)
        render json: { error: 'Bad request', message: exception.message }, status: :bad_request
      end

      def render_error(message, status: :unprocessable_entity)
        render json: { error: message }, status: status
      end

      def render_success(data, status: :ok)
        render json: data, status: status
      end
    end
  end
end
