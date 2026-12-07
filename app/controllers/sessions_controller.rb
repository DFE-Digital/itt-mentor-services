class SessionsController < ApplicationController
  skip_before_action :authenticate_user!, only: %i[new callback failure]
  before_action :redirect_to_after_sign_in_path, only: %i[new], if: :user_signed_in?

  def new; end

  def callback
    DfESignInUser.begin_session!(session, request.env["omniauth.auth"])
    sign_in_user&.claim_invitations!

    if current_user
      [current_user, sign_in_user.school_user, sign_in_user.provider_user].compact.uniq.each do |user|
        DfESignIn::MergeUnusedUser.call(current_user: user, sign_in_user:)
      end
      DfESignIn::UserUpdate.call(current_user:, sign_in_user:)

      redirect_to after_sign_in_path
    else
      DfESignInUser.end_session!(session)
      redirect_to after_sign_out_path, flash: {
        heading: I18n.t(".you_do_not_have_access_to_this_service"),
        success: false,
      }
    end
  end

  def destroy
    DfESignInUser.end_session!(session)

    redirect_to sign_in_user.logout_url(request), allow_other_host: true
  end

  def failure
    dfe_sign_in_uid = session.fetch("dfe_sign_in_user", {})["dfe_sign_in_uid"]
    Sentry.capture_message("DSI failure with #{params[:message]} for dfe_sign_in_uid: #{dfe_sign_in_uid}")

    DfESignInUser.end_session!(session)

    redirect_to internal_server_error_path
  end
end
