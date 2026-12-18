# frozen_string_literal: true

module RecordingStudioUser
  module AuthEmailStep
    def auth_sign_up_email_path
      host_suffix_or_engine(:new_user_registration_path, "/email", :sign_up_email_path)
    end

    def auth_sign_in_email_path
      host_suffix_or_engine(:new_user_session_path, "/email", :sign_in_email_path)
    end

    def auth_sign_up_continue_path
      RecordingStudioUser::ReturnTo.with_query(auth_sign_up_path, variant: params[:variant])
    end

    def auth_email_step_path(screen)
      sign_up = screen.to_sym == :sign_up
      path = RecordingStudioUser::ReturnTo.with_query(
        sign_up ? auth_sign_up_email_path : auth_sign_in_email_path,
        return_to: auth_carried_return_to,
        popup: auth_carried_popup?,
        variant: sign_up ? params[:variant] : nil
      )
      return path if sign_up

      append_email_query(path)
    end

    def append_email_query(path)
      email = RecordingStudioUser::AuthEmailPrefill.safe_email(params[:email])
      return path if email.blank?

      joiner = path.include?("?") ? "&" : "?"
      "#{path}#{joiner}#{Rack::Utils.build_query(email: email)}"
    end

    def auth_switch_link(screen)
      sign_up = screen.to_sym == :sign_up
      carried = { return_to: auth_carried_return_to, popup: auth_carried_popup? }
      {
        prompt: t(sign_up ? "recording_studio_user.auth.already_have_one" : "recording_studio_user.auth.no_account"),
        label: t(sign_up ? "recording_studio_user.auth.log_in" : "recording_studio_user.auth.sign_up"),
        href: sign_up ? recording_studio_user_sign_in_path(**carried) : recording_studio_user_sign_up_path(**carried)
      }
    end
  end

  module AuthRoutesHelper
    include AuthEmailStep

    def otp_registration_password_path
      host_suffix_or_engine(:new_user_registration_path, "/password", :sign_up_password_path)
    end

    def otp_registration_otp_path
      host_suffix_or_engine(:new_user_registration_path, "/otp", :sign_up_otp_path)
    end

    def otp_registration_verify_path
      host_or_engine(:verify_user_registration_path, :sign_up_verify_path)
    end

    def otp_registration_resend_path
      host_or_engine(:resend_user_registration_path, :sign_up_resend_path)
    end

    def otp_session_password_path
      host_suffix_or_engine(:new_user_session_path, "/password", :sign_in_password_path)
    end

    def otp_session_otp_path
      host_suffix_or_engine(:new_user_session_path, "/otp", :sign_in_otp_path)
    end

    def otp_session_verify_path
      host_or_engine(:verify_user_session_path, :sign_in_verify_path)
    end

    def otp_session_resend_path
      host_or_engine(:resend_user_session_path, :sign_in_resend_path)
    end

    def password_session_path
      host_or_engine(:user_session_path, :sign_in_password_path)
    end

    def password_session_code_path
      host_or_engine(:user_session_code_path, :sign_in_password_code_path)
    end

    def password_registration_path
      host_or_engine(:user_registration_path, :sign_up_password_path)
    end

    def auth_sign_up_path
      host_or_engine(:new_user_registration_path, :sign_up_path)
    end

    def auth_sign_in_path
      host_or_engine(:new_user_session_path, :sign_in_path)
    end

    def auth_new_password_path
      host_or_engine(:new_user_password_path, :new_password_path)
    end

    def auth_password_path
      host_or_engine(:user_password_path, :password_path)
    end

    def auth_edit_password_path
      host_or_engine(:edit_user_password_path, :edit_password_path)
    end

    def continue_session_path
      auth_sign_in_path
    end

    def continue_registration_path
      auth_sign_up_path
    end

    def recording_studio_user_sign_in_path(return_to: nil, popup: false)
      RecordingStudioUser.auth_url_for(:sign_in, return_to: return_to, popup: popup)
    end

    def recording_studio_user_sign_up_path(return_to: nil, popup: false, variant: nil)
      RecordingStudioUser.auth_url_for(:sign_up, return_to: return_to, popup: popup, variant: variant)
    end

    def otp_direct_challenge_path
      host_or_engine(:recording_studio_user_otp_challenge_path, :otp_direct_challenge_path)
    end

    def otp_direct_resend_path
      host_or_engine(:recording_studio_user_otp_resend_path, :otp_direct_resend_path)
    end

    def auth_carried_return_to
      params[:return_to].presence || session[RecordingStudioUser::ReturnTo::SESSION_KEY]
    end

    def auth_carried_popup?
      params[:popup].to_s == "1" || session[RecordingStudioUser::ReturnTo::POPUP_KEY] == true
    end

    private

    def host_routes?(route_name)
      respond_to?(:main_app) && main_app.respond_to?(route_name)
    end

    def host_or_engine(host_route, engine_route)
      if host_routes?(host_route)
        main_app.public_send(host_route)
      else
        recording_studio_users.public_send(engine_route)
      end
    end

    def host_suffix_or_engine(host_route, suffix, engine_route)
      if host_routes?(host_route)
        "#{main_app.public_send(host_route)}#{suffix}"
      else
        recording_studio_users.public_send(engine_route)
      end
    end

    def host_new_user_registration_path
      main_app.new_user_registration_path
    end

    def host_new_user_session_path
      main_app.new_user_session_path
    end
  end
end
