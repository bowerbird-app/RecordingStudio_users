# frozen_string_literal: true

module RecordingStudioUser
  module Headless
    class RegistrationsController < ActionController::API
      wrap_parameters false

      before_action :require_headless_registration!
      before_action :require_json!

      def create
        result = Services::StartHeadlessRegistration.call(email: params[:email], request: request)
        return render_invalid_email if result.failure?
        return render_throttled if result.value[:status] == :throttled

        render json: result.value, status: :ok
      end

      def verify
        result = Services::VerifyHeadlessRegistration.call(
          challenge_id: params[:challenge_id],
          code: params[:code]
        )
        return render_verification_failed if result.failure?

        render json: { status: result.value.fetch(:status) }, status: :ok
      end

      private

      def require_headless_registration!
        return if RecordingStudioUser.config.headless_registration_active?

        head :not_found
      end

      def require_json!
        return if performed?
        return if request.content_mime_type == Mime[:json]

        render json: { error: "unsupported_media_type" }, status: :unsupported_media_type
      end

      def render_invalid_email
        render json: { error: "invalid_email" }, status: :unprocessable_entity
      end

      def render_throttled
        render json: { error: "too_many_requests" }, status: :too_many_requests
      end

      def render_verification_failed
        render json: { error: "verification_failed" }, status: :unprocessable_entity
      end
    end
  end
end
