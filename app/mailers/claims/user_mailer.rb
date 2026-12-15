class Claims::UserMailer < Claims::ApplicationMailer
  def user_membership_created_notification(user, organisation)
    notify_email to: user.email,
                 subject: t(".subject", service_name:),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   organisation_name: organisation.name,
                   academic_year_name: AcademicYear.for_latest_claim_window.name,
                   service_name:,
                   support_email:,
                   sign_in_url: sign_in_url(utm_source: "email", utm_medium: "notification", utm_campaign: "school"),
                   sign_in_approver_url: "https://edd-help.signin.education.gov.uk/contact/create-account#:~:text=An%20approver%20is%20someone%20at%20your%20organisation%20responsible,person%2C%20such%20as%20an%20administrator%2C%20manager%2C%20or%20headteacher",
                 )
  end

  def user_membership_destroyed_notification(user, organisation)
    notify_email to: user.email,
                 subject: t(".subject", service_name:),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   organisation_name: organisation.name,
                   service_name:,
                   support_email:,
                 )
  end

  def claim_submitted_notification(user, claim)
    link_to_claim = claims_school_claim_url(id: claim.id, school_id: claim.school.id, utm_source: "email", utm_medium: "notification", utm_campaign: "school")

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   organisation_name: claim.school_name,
                   reference: claim.reference,
                   amount: claim.amount.format(symbol: true, decimal_mark: ".", no_cents: false),
                   mentor_count: claim.mentors.count,
                   provider_name: claim.provider_name,
                   support_email:,
                   link_to_claim:,
                 )
  end

  def claim_created_support_notification(user, claim)
    link_to_claim = claims_school_claim_url(id: claim.id, school_id: claim.school.id, utm_source: "email", utm_medium: "notification", utm_campaign: "school")

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   organisation_name: claim.school_name,
                   reference: claim.reference,
                   amount: claim.amount.format(symbol: true, decimal_mark: ".", no_cents: false),
                   support_email:,
                   link_to_claim:,
                 )
  end

  def claim_payment_in_progress_notification(user, claim)
    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   paid_date: l(claim.date_paid.to_date, format: :long),
                   contact_us_date: l(claim.date_paid.to_date + 7.days, format: :long),
                   support_email:,
                   service_name:,
                 )
  end

  def claim_paid_notification(user, claim)
    link_to_claim = claims_school_claim_url(id: claim.id, school_id: claim.school.id, utm_source: "email", utm_medium: "notification", utm_campaign: "school")

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   payment_destination: claim.paid_to_la ? "your local authority" : "the bank account linked to your organisation",
                   date_paid: l(claim.date_paid.to_date, format: :long),
                   claim_reference: claim.reference,
                   claim_amount: claim.amount.format(symbol: true, decimal_mark: ".", no_cents: false),
                   link_to_claim:,
                   support_email:,
                   service_name:,
                 )
  end

  def claim_requires_clawback(user, claim)
    link_to_claim = claims_school_claim_url(id: claim.id, school_id: claim.school.id, utm_source: "email", utm_medium: "notification", utm_campaign: "school")

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         claim_reference: claim.reference,
                         clawback_amount: claim.total_clawback_amount.format(symbol: true, decimal_mark: ".", no_cents: false),
                         link_to_claim:,
                         support_email:,
                         service_name:,
                         service_url: claims_root_url(utm_source: "email", utm_medium: "notification", utm_campaign: "school"))
  end

  def claims_have_not_been_submitted(user)
    academic_year_name = claim_window.academic_year_name
    deadline = l(claim_window.ends_on, format: :long)

    notify_email to: user.email,
                 subject: t(".subject", deadline:),
                 body: t(
                   ".body",
                   claim_window: Claims::ClaimWindow.current,
                   user_name: user.first_name,
                   deadline:,
                   academic_year_name:,
                   service_name:,
                   support_email:,
                   sign_in_url: sign_in_url(utm_source: "email", utm_medium: "notification", utm_campaign: "school"),
                 )
  end

  def your_school_has_not_signed_in(user)
    academic_year_name = claim_window.academic_year_name
    deadline = l(claim_window.ends_on, format: :long)
    user_schools = user.schools
                     .joins(:users, :eligible_claim_windows)
                     .where(eligible_claim_windows: { id: eligible_claim_windows.ids })
                     .where(users: { last_signed_in_at: nil })
                     .where.not(id: Claims::School.joins(:users).where.not(users: { last_signed_in_at: nil }))
    user_school_names = user_schools.order(:name).pluck(:name).to_sentence

    notify_email to: user.email,
                 subject: t(".subject", deadline:),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   user_school_names:,
                   deadline:,
                   academic_year_name:,
                   service_name:,
                   support_email:,
                 )
  end

  def your_school_has_signed_in_but_not_claimed(user)
    academic_year_name = claim_window.academic_year_name
    deadline = l(claim_window.ends_on, format: :long)
    user_schools = user.schools
                       .joins(:users, :eligible_claim_windows)
                       .where.not(users: { last_signed_in_at: nil })
                       .where(eligible_claim_windows: { id: eligible_claim_windows.ids })
                       .where.missing(:claims)
    user_school_names = user_schools.order(:name).pluck(:name).to_sentence

    notify_email to: user.email,
                 subject: t(".subject", deadline:),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   user_school_names:,
                   deadline:,
                   academic_year_name:,
                   service_name:,
                   support_email:,
                 )
  end

  def claims_assigned_to_invalid_provider(user)
    claims = Claims::Claim.where(created_by: user, status: :invalid_provider).order(:reference)
    claims_string = claims.pluck(:reference).to_sentence

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(
                   ".body",
                   user_name: user.first_name,
                   support_email:,
                   service_name:,
                   claims: claims_string,
                 )
  end

  def claim_rejected_by_provider(user, claim)
    claim = claim.decorate

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         claim_reference: claim.reference,
                         provider_name: claim.provider_name,
                         amendment_details: amendment_details(claim),
                         evidence_deadline: evidence_deadline(claim),
                         support_email:,
                         service_name:)
  end

  def claim_rejected_by_provider_reminder(user, claim)
    claim = claim.decorate

    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         claim_reference: claim.reference,
                         provider_name: claim.provider_name,
                         amendment_details: amendment_details(claim),
                         evidence_deadline: evidence_deadline(claim),
                         support_email:,
                         service_name:)
  end

  def claim_amendment_evidence_deadline_passed_notification(user, claim)
    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         provider_name: claim.provider_name,
                         claim_reference: claim.reference,
                         school_name: claim.school_name,
                         evidence_deadline: evidence_deadline(claim),
                         service_name:)
  end

  def audit_response_period_changed_notification(user, window, previous_days)
    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         academic_year_name: window.academic_year_name,
                         window_dates: "#{l(window.starts_on, format: :long)} to #{l(window.ends_on, format: :long)}",
                         audit_response_days: window.audit_response_days,
                         previous_audit_response_days: previous_days,
                         support_email:,
                         service_name:)
  end

  def your_school_is_eligible_to_claim(user, school)
    notify_email to: user.email,
                 subject: t(".subject"),
                 body: t(".body",
                         user_name: user.first_name,
                         school_name: school.name,
                         support_email:,
                         sign_in_url: sign_in_url(utm_source: "email", utm_medium: "notification", utm_campaign: "school"))
  end

  private

  def amendment_details(claim)
    mentor_trainings = claim.mentor_trainings.not_assured.order_by_mentor_full_name

    mentor_trainings.map { |mentor_training|
      t(
        "claims.user_mailer.claim_rejected_by_provider.mentor_amendment",
        mentor_name: mentor_training.mentor_full_name,
        original_hours: mentor_training.hours_completed,
        amended_hours: mentor_training.corrected_hours_completed,
        provider_name: claim.provider_name,
        provider_comment: mentor_training.reason_not_assured,
      )
    }.join("\n\n")
  end

  def evidence_deadline(claim)
    l(claim.amendment_evidence_deadline, format: :long)
  end

  def claim_window
    @claim_window ||= Claims::ClaimWindow.current
  end

  def eligible_claim_windows
    @eligible_claim_windows ||= Claims::ClaimWindow.where(academic_year_id: claim_window.academic_year_id)
  end
end
