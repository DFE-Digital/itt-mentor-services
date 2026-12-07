class DfESignInUser
  # Sessions timeout after this period of inactivity
  SESSION_TIMEOUT = 2.hours

  attr_reader :email, :dfe_sign_in_uid, :id_token, :provider, :service, :first_name, :last_name

  def initialize(email:, dfe_sign_in_uid:, first_name:, last_name:, service:, id_token: nil, provider: nil)
    @email = email&.downcase
    @dfe_sign_in_uid = dfe_sign_in_uid
    @first_name = first_name
    @last_name = last_name
    @id_token = id_token
    @provider = provider&.to_s
    @service = service
  end

  def self.begin_session!(session, omniauth_payload)
    session["dfe_sign_in_user"] = {
      "email" => omniauth_payload.dig("info", "email"),
      "dfe_sign_in_uid" => omniauth_payload["uid"],
      "first_name" => omniauth_payload.dig("info", "first_name"),
      "last_name" => omniauth_payload.dig("info", "last_name"),
      "last_active_at" => Time.current,
      "id_token" => omniauth_payload.dig("credentials", "id_token"),
      "provider" => omniauth_payload["provider"],
    }
  end

  def self.load_from_session(session, service:)
    dfe_sign_in_session = session["dfe_sign_in_user"]
    return unless dfe_sign_in_session

    # Users who signed in before session expiry was implemented will not have
    # `last_active_at` set. In that case, force them to sign in again.
    return unless dfe_sign_in_session["last_active_at"]

    return if dfe_sign_in_session.fetch("last_active_at") < SESSION_TIMEOUT.ago

    dfe_sign_in_session["last_active_at"] = Time.current

    new(
      email: dfe_sign_in_session["email"],
      dfe_sign_in_uid: dfe_sign_in_session["dfe_sign_in_uid"],
      first_name: dfe_sign_in_session["first_name"],
      last_name: dfe_sign_in_session["last_name"],
      id_token: dfe_sign_in_session["id_token"],
      provider: dfe_sign_in_session["provider"],
      service:,
    )
  end

  def logout_url(request)
    if signed_in_from_dfe?
      dfe_logout_url(request)
    else
      "/auth/developer/sign-out"
    end
  end

  def user
    @user ||= User.where(type: user_klasses.map(&:to_s))
      .and(uid_match.or(unclaimed_invitation_match))
      .order(Arel.sql(user_type_priority_sql), Arel.sql(uid_match_priority_sql), :created_at)
      .first
  end

  # A person can have both a Claims::User and a Claims::ProviderUser record.
  # These return the record of each type, if any, regardless of which one
  # `user` resolves to.
  def school_user
    claims_user_of(Claims::User)
  end

  def provider_user
    claims_user_of(Claims::ProviderUser)
  end

  def self.end_session!(session)
    session.clear
  end

  private

  # Established users are matched by DfE Sign In uid only.
  def uid_match
    return User.none if dfe_sign_in_uid.blank?

    User.where(dfe_sign_in_uid:)
  end

  # Email matching is restricted to unclaimed (pre-seeded invitation) records.
  def unclaimed_invitation_match
    return User.none if email.blank?

    User.where(dfe_sign_in_uid: nil, email:)
  end

  def claims_user_of(klass)
    return unless service == :claims

    # Match on the DfE Sign In uid where the record has one (it is set on first
    # sign in), and only fall back to email for records without a uid.
    by_email = klass.where(dfe_sign_in_uid: nil, email:)
    candidates = dfe_sign_in_uid.present? ? klass.where(dfe_sign_in_uid:).or(by_email) : by_email

    candidates.order(Arel.sql("dfe_sign_in_uid IS NULL"), :created_at).first
  end

  def support_user_klass
    case service
    when :placements
      Placements::SupportUser
    when :claims
      Claims::SupportUser
    end
  end

  def user_klasses
    case service
    when :placements
      [support_user_klass, Placements::User]
    when :claims
      [support_user_klass, Claims::User, Claims::ProviderUser]
    end
  end

  def user_type_priority_sql
    # Ensure support users take precedence if duplicate records exist for an email/uid.
    parts = user_klasses.each_with_index.map { |klass, index| "WHEN '#{klass}' THEN #{index}" }
    "CASE type #{parts.join(" ")} ELSE 999 END"
  end

  def uid_match_priority_sql
    User.sanitize_sql_array(["CASE WHEN dfe_sign_in_uid = ? THEN 0 ELSE 1 END", dfe_sign_in_uid.to_s])
  end

  def signed_in_from_dfe?
    @provider == "dfe"
  end

  def dfe_logout_url(request)
    uri = URI("#{ENV["DFE_SIGN_IN_ISSUER_URL"]}/session/end")
    uri.query = {
      id_token_hint: @id_token,
      post_logout_redirect_uri: "#{request.base_url}/auth/dfe/sign-out",
    }.to_query
    uri.to_s
  end
end
