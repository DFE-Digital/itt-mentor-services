require "rails_helper"

RSpec.describe Claims::UserMailer, type: :mailer do
  describe "#user_membership_created_notification" do
    subject(:invite_email) { described_class.user_membership_created_notification(user, organisation) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let(:organisation) { create(:claims_school, name: "Shelbyville Elementary") }
    let!(:claim_window) { create(:claim_window, :current) }

    it "sends the invitation" do
      expect(invite_email.to).to contain_exactly(user.email)
      expect(invite_email.subject).to eq("Invitation to join Claim funding for mentor training")
      expect(invite_email.body).to have_text <<~EMAIL
        Dear Joe,

        You have been invited to join the Claim funding for mentor training service for Shelbyville Elementary because you are a [DfE-sign approver](https://edd-help.signin.education.gov.uk/contact/create-account#:~:text=An%20approver%20is%20someone%20at%20your%20organisation%20responsible,person%2C%20such%20as%20an%20administrator%2C%20manager%2C%20or%20headteacher) for your organisation.

        If you are not the right person in your organisation to submit funding claims for initial teacher training (ITT) general mentor training, please:

        - access the service using DfE sign-in and add an appropriate colleague in the Users section
        - forward this email to the appropriate colleague after adding them as a user

        # Claim funding for mentor training service

        This new DfE service enables schools and education organisations to claim funding for the time spent becoming an ITT general mentor.

        Your organisation has been added to the service because an accredited ITT provider has informed DfE that one or more trainee teachers have undertaken a school placement there during academic year #{claim_window.academic_year_name}.

        # Sign in to submit claims

        Sign in using DfE sign-in:

        [http://claims.localhost/sign-in?utm_campaign=school&utm_medium=notification&utm_source=email](http://claims.localhost/sign-in?utm_campaign=school&utm_medium=notification&utm_source=email)

        If your colleague needs to create a DfE Sign-in account, they can do this after clicking "Sign in using DfE Sign-in"

        After creating a DfE Sign-in account, they will need to return to this email and [sign in to access the service](http://claims.localhost/sign-in?utm_campaign=school&utm_medium=notification&utm_source=email)

        # Prior to submitting claims

        We recommend confirming with your accredited ITT provider the number of hours you are claiming, as they may be asked to provide evidence to support this claim.

        # Give feedback or report a problem

        If you have any questions or feedback, please contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        Regards

        Claim funding for mentor training team
      EMAIL
    end

    context "when HostingEnvironment.env is 'production'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("production")
      end

      it "does not prepend the hosting environment to the subject" do
        expect(invite_email.subject).to eq("Invitation to join Claim funding for mentor training")
      end
    end

    context "when HostingEnvironment.env is 'staging'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("staging")
      end

      it "prepends the hosting environment to the subject" do
        expect(invite_email.subject).to eq("[STAGING] Invitation to join Claim funding for mentor training")
      end
    end

    context "when there is no current claim window" do
      before do
        allow(Claims::ClaimWindow).to receive_messages(current: nil, previous: nil)
      end

      it "uses the academic year for the current date" do
        expect(invite_email.body).to have_text(
          "during academic year #{AcademicYear.current.name}",
        )
      end
    end
  end

  describe "#user_membership_destroyed_notification" do
    subject(:removal_email) { described_class.user_membership_destroyed_notification(user, organisation) }

    let(:user) { create(:claims_user) }
    let(:organisation) { create(:claims_school) }

    it "sends expected message to user" do
      expect(removal_email.to).to contain_exactly user.email
      expect(removal_email.subject).to eq "You have been removed from Claim funding for mentor training"
      expect(removal_email.body).to have_text <<~EMAIL
        Dear #{user.first_name},

        You have been removed from the Claim funding for mentor training service for #{organisation.name}.

        # Give feedback or report a problem

        If you have any questions or feedback, please contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        Regards

        Claim funding for mentor training team
      EMAIL
    end

    context "when HostingEnvironment.env is 'production'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("production")
      end

      it "does not prepend the hosting environment to the subject" do
        expect(removal_email.subject).to eq("You have been removed from Claim funding for mentor training")
      end
    end

    context "when HostingEnvironment.env is 'staging'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("staging")
      end

      it "prepends the hosting environment to the subject" do
        expect(removal_email.subject).to eq("[STAGING] You have been removed from Claim funding for mentor training")
      end
    end
  end

  describe "#claim_submitted_notification" do
    subject(:claim_confirmation_email) { described_class.claim_submitted_notification(user, claim) }

    context "when a claim has been submitted" do
      let(:user) { create(:claims_user) }
      let(:school) { create(:claims_school, region: regions(:inner_london)) }
      let(:claim) { create(:claim, reference: "123", school:) }

      it "sends the confirmation email" do
        create(:mentor_training, claim:, hours_completed: 10)

        expect(claim_confirmation_email.to).to contain_exactly(user.email)
        expect(claim_confirmation_email.subject).to eq("Claim submitted for mentor training funding")
        expect(claim_confirmation_email.body.to_s.squish).to eq(<<~EMAIL.squish)
          Dear #{user.first_name},

          You have submitted a claim for mentor training funding on behalf of #{claim.school_name}.

          * Claim reference: #{claim.reference}
          * Claim amount: #{claim.amount.format(symbol: true, decimal_mark: ".", no_cents: false)}
          * Number of mentors: #{claim.mentors.count}
          * Training provider: #{claim.provider_name}

          See your claims on the claim funding for mentor training website:

          http://claims.localhost/schools/#{school.id}/claims/#{claim.id}?utm_campaign=school&utm_medium=notification&utm_source=email

          # Contact us

          If you need any help or have any feedback, contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk). It may take up to 5 days to receive a response.

          from Claim funding for mentor training at Department for Education
        EMAIL
      end

      context "when HostingEnvironment.env is 'production'" do
        before do
          allow(HostingEnvironment).to receive(:env).and_return("production")
        end

        it "does not prepend the hosting environment to the subject" do
          expect(claim_confirmation_email.subject).to eq("Claim submitted for mentor training funding")
        end
      end

      context "when HostingEnvironment.env is 'staging'" do
        before do
          allow(HostingEnvironment).to receive(:env).and_return("staging")
        end

        it "prepends the hosting environment to the subject" do
          expect(claim_confirmation_email.subject).to eq("[STAGING] Claim submitted for mentor training funding")
        end
      end
    end
  end

  describe "#claim_created_support_notification" do
    subject(:claim_confirmation_email) { described_class.with(service: support_user.service).claim_created_support_notification(user_of_a_school, claim) }

    context "when a claim has been created" do
      let(:support_user) { create(:claims_support_user, :colin) }
      let(:school) { create(:claims_school, region: regions(:inner_london)) }
      let(:claim) { create(:claim, reference: "123", school:) }
      let(:user_of_a_school) { create(:claims_user, email: "babagoli@gmail.com", user_memberships: [build(:user_membership, organisation: school)]) }
      let(:email) { user_of_a_school.email }

      it "sends a notification email to every user for the school" do
        create(:mentor_training, claim:, hours_completed: 10)

        expect(claim_confirmation_email.to).to contain_exactly(email)
        expect(claim_confirmation_email.subject).to eq("New draft claim for mentor training")
        expect(claim_confirmation_email.body.to_s.strip).to eq(<<~EMAIL.strip)
          Dear #{user_of_a_school.first_name},

          We have added a draft claim for mentor training for #{claim.school_name}.
            Your claim reference is #{claim.reference}.

          You can view the claim, edit and submit it on Claim funding for mentor training:

          http://claims.localhost/schools/#{school.id}/claims/#{claim.id}?utm_campaign=school&utm_medium=notification&utm_source=email

          # Give feedback or report a problem

          If you have any questions or feedback, please contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

          Regards

          Claim funding for mentor training team
        EMAIL
      end

      context "when HostingEnvironment.env is 'production'" do
        before do
          allow(HostingEnvironment).to receive(:env).and_return("production")
        end

        it "does not prepend the hosting environment to the subject" do
          expect(claim_confirmation_email.subject).to eq("New draft claim for mentor training")
        end
      end

      context "when HostingEnvironment.env is 'staging'" do
        before do
          allow(HostingEnvironment).to receive(:env).and_return("staging")
        end

        it "prepends the hosting environment to the subject" do
          expect(claim_confirmation_email.subject).to eq("[STAGING] New draft claim for mentor training")
        end
      end
    end
  end

  describe "#claim_requires_clawback" do
    subject(:clawback_email) { described_class.claim_requires_clawback(user, claim) }

    let(:user) { create(:claims_user) }
    let(:school) { build(:claims_school, region: regions(:inner_london)) }
    let(:claim) { build(:claim, reference: "123", school:) }
    let(:mentor_trainings) do
      create_list(:mentor_training,
                  2,
                  :rejected,
                  claim:,
                  hours_completed: 5,
                  hours_clawed_back: 2)
    end

    before { mentor_trainings }

    it "sends the clawback email" do
      expect(clawback_email.to).to contain_exactly(user.email)
      expect(clawback_email.subject).to eq("Your funding for mentor training will be taken back")
      expect(clawback_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear #{user.first_name},

        A claim you made was audited and there was insufficient proof from you that some or all of the claim was valid. Your funding for mentor training will be taken from you and returned to the Department for Education.

        Retrieving this funding is known as clawback.

        Amount being clawed back: £214.40
        Claim reference: 123

        You can view the claim on Claim funding for mentor training:

        http://claims.localhost/schools/#{school.id}/claims/#{claim.id}?utm_campaign=school&utm_medium=notification&utm_source=email

        # What happens next
        The funds will automatically be taken from you.

        For academies, any recovery will be offset in your next available monthly payment. For maintained schools, any recovery will be offset in your local authority’s next available monthly payment and they will recover funding from you via their usual processes.

        Sign in to your account on Claim funding for mentor training to see more details:
        http://claims.localhost/?utm_campaign=school&utm_medium=notification&utm_source=email

        # Contact us
        If you need any help, contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk). It may take up to 5 days to receive a response.

        Regards
        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#claim_payment_in_progress_notification" do
    subject(:payment_in_progress_email) { described_class.claim_payment_in_progress_notification(user, claim) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let(:school) { create(:claims_school, name: "Shelbyville Elementary", region: regions(:inner_london)) }
    let(:claim) { create(:claim, :paid, reference: "123", school:, date_paid: Date.new(2026, 10, 8)) }

    it "sends the payment in progress email" do
      expect(payment_in_progress_email.to).to contain_exactly(user.email)
      expect(payment_in_progress_email.subject).to eq("Your mentor training claim payment is being processed")
      expect(payment_in_progress_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        You submitted a funding claim for initial teacher training (ITT) mentor training.

        You can expect to receive payment by 8 October 2026.

        Maintained schools and maintained alternative provision settings will receive payment via their local authority.

        If you do not receive the payment by 15 October 2026, contact the claim funding for mentor training team.

        # What happens next

        You do not need to take any action.

        We will send another email when your claim has been paid.

        # Contact us

        If you need help, contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        [Learn more about funding for mentor training on GOV.UK](https://www.gov.uk/government/publications/initial-teacher-training-reform-funding-guidance)

        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#claim_paid_notification" do
    subject(:paid_email) { described_class.claim_paid_notification(user, claim) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let(:school) { create(:claims_school, name: "Shelbyville Elementary", region: regions(:inner_london)) }
    let(:claim) do
      create(:claim, :paid, reference: "123", school:, paid_to_la: true, date_paid: Date.new(2026, 9, 21))
    end

    it "sends the claim paid email" do
      expect(paid_email.to).to contain_exactly(user.email)
      expect(paid_email.subject).to eq("Your mentor training claim has been paid")
      expect(paid_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        Your funding claim for initial teacher training (ITT) mentor training has been paid.

        Your payment for this claim has been sent to your local authority.

        * Payment date: 21 September 2026
        * Claim reference: 123
        * Claim amount: #{claim.amount.format(symbol: true, decimal_mark: ".", no_cents: false)}

        You can [log into the service](http://claims.localhost/schools/#{school.id}/claims/#{claim.id}?utm_campaign=school&utm_medium=notification&utm_source=email) to view the payment status, payment date and whether the payment was made to your local authority or directly to your organisation.

        # What you need to do

        In line with the conditions of grant, schools should keep evidence of the expenditure they claim for the general mentor role for assurance purposes.

        # Contact us

        If you need help, contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        [Learn more about funding for mentor training on GOV.UK](https://www.gov.uk/government/publications/initial-teacher-training-reform-funding-guidance)

        Claim funding for mentor training team
      EMAIL
    end

    context "when the claim was paid directly to the organisation" do
      let(:claim) do
        create(:claim, :paid, reference: "123", school:, paid_to_la: false, date_paid: Date.new(2026, 9, 21))
      end

      it "says the payment was sent to the organisation's bank account" do
        expect(paid_email.body.to_s.squish).to include("Your payment for this claim has been sent to the bank account linked to your organisation.")
      end
    end
  end

  describe "#claims_have_not_been_submitted" do
    subject(:claims_not_submitted_email) { described_class.claims_have_not_been_submitted(user) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let!(:claim_window) { create(:claim_window, :current) }

    it "sends the claims not submitted email" do
      expect(claims_not_submitted_email.to).to contain_exactly(user.email)
      expect(claims_not_submitted_email.subject).to eq("Deadline #{I18n.l(claim_window.ends_on, format: :long)}: Claim Your ITT Mentor Training Funding")
      expect(claims_not_submitted_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        The Claim Funding for ITT Mentoring Training digital service launched in April 2025.

        We believe your school is eligible to claim funding for the time your Initial Teacher Training (ITT) mentors spent in training this academic year.

        If your school has been added to the Register trainee teacher service by your accredited provider, you should have been onboarded and are eligible to claim. However, we’ve not yet received a claim from you.

        ## Eligibility Criteria

        To claim funding, an ITT mentor must have:

        - Completed up to 20 hours of initial mentor training
        - Mentored at least one trainee during the #{claim_window.academic_year_name} academic year

        ## How to access the service

        Check if you’ve received an onboarding email from DfE.

        If not, ask your school’s DfE Sign-in approver if they’ve received it and can add users.

        If no one has received it, confirm with your accredited provider that your school is on the Register trainee teacher service.

        For further help see [additional guidance](https://assets.publishing.service.gov.uk/media/67448404e26d6f8ca3cb358d/General_mentor_training_-_additional_guidance.pdf) or contact: [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        ## How to make a claim

        To make a claim, you will need to:

        - Sign in using your DfE Sign-in account*
        - Claim for ITT general mentors only (if you’re claiming for ECT mentors, [follow this guidance](https://www.gov.uk/guidance/funding-and-eligibility-for-ecf-based-training))
        - Ensure the mentor’s name matches the Teacher Register (update names via Access Teaching Qualifications if needed)**

        \\*DfE Sign-in now uses multi-factor authentication. You may need to create a new account with a secure password.
        \\*\\*To update a mentor’s name, submit a change via [Access Teaching Qualifications](https://www.gov.uk/guidance/access-your-teaching-qualifications).

        ## Important

        The deadline to submit claims is #{I18n.l(claim_window.ends_on, format: :long)}.

        For more information, see [additional guidance](https://assets.publishing.service.gov.uk/media/67448404e26d6f8ca3cb358d/General_mentor_training_-_additional_guidance.pdf) or email [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).

        Kind regards,

        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "claims_assigned_to_invalid_provider" do
    subject(:claims_assigned_to_invalid_provider_email) { described_class.claims_assigned_to_invalid_provider(user) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let(:claims) do
      [
        create(:claim, reference: "123", school: school, created_by: user, status: :invalid_provider),
        create(:claim, reference: "456", school: school, created_by: user, status: :invalid_provider),
        create(:claim, reference: "789", school: school, created_by: user, status: :invalid_provider),
      ]
    end
    let(:school) { create(:claims_school, name: "Shelbyville Elementary") }

    before { claims }

    it "sends the invalid provider email" do
      expect(claims_assigned_to_invalid_provider_email.to).to contain_exactly(user.email)
      expect(claims_assigned_to_invalid_provider_email.subject).to eq("Action by 5 December: Change your ITT mentor funding claim to ensure it gets paid")
      expect(claims_assigned_to_invalid_provider_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe

        Thank you for using the Claim funding for mentor training service.

        The following claims, submitted by your school, cannot be processed because the ITT provider recorded is not an accredited provider:

        #{claims.pluck(:reference).to_sentence}

        To ensure your claims can be processed and paid, please log-in to the service and record the accredited provider. You will need to do this for each claim with the “Invalid provider” status.

        ## What You Need to Do

        To update your accredited provider:

        1. Log in to the Claim funding for mentor training service
        2. Go to the ‘Claims’ tab
        3. Click on a claim with the "Invalid provider" status
        4. Click ‘Change’ next to your current provider selection
        5. Enter your accredited provider's name in the search box
        6. Click ‘Continue’

        ## Deadline: Friday 5 December 2025

        Please update your provider information by this date to avoid delays in payment.

        If you are unsure who the accredited provider is, contact your ITT provider to confirm or review this list: [https://www.gov.uk/government/publications/accredited-initial-teacher-training-itt-providers/list-of-providers-accredited-to-deliver-itt-from-september-2024]([https://www.gov.uk/government/publications/accredited-initial-teacher-training-itt-providers/list-of-providers-accredited-to-deliver-itt-from-september-2024).

        If you have any questions, contact us at:
        [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk)

        Kind regards,
        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#your_school_has_not_signed_in" do
    subject(:school_not_signed_in_email) { described_class.your_school_has_not_signed_in(user) }

    let!(:claim_window) { create(:claim_window, :current) }
    let(:hogwarts_eligibility) { build(:eligibility, claim_window:) }
    let(:hogwarts) { build(:claims_school, name: "Hogwarts", eligibilities: [hogwarts_eligibility]) }
    let(:springfield_eligibility) { build(:eligibility, claim_window:) }
    let(:springfield_elementary) { build(:claims_school, name: "Springfield Elementary", eligibilities: [springfield_eligibility]) }
    let(:user) { create(:claims_user, first_name: "Joe", schools: [hogwarts, springfield_elementary]) }

    it "sends the school not signed in email" do
      expect(school_not_signed_in_email.to).to contain_exactly(user.email)
      expect(school_not_signed_in_email.subject).to eq("Deadline #{I18n.l(claim_window.ends_on, format: :long)}: Claim funding for ITT Mentor training")
      expect(school_not_signed_in_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        The Claim Funding for ITT Mentoring Training digital service launched in April 2025.

        We believe your school is eligible to claim funding for the time your Initial Teacher Training (ITT) mentors spent in training this academic year, but we can see you’ve not yet accessed the service.

        Your eligible schools include Hogwarts and Springfield Elementary.

        If your school has been added to the Register trainee teacher service by your accredited provider, you should have been onboarded and are eligible to claim. Follow the simple steps below to access the service and claim funding for your ITT Mentor training for the #{claim_window.academic_year_name} academic year.

        ## Eligibility Criteria

        To claim funding, an ITT mentor must have:

        - Completed up to 20 hours of initial mentor training
        - Mentored at least one trainee during the #{claim_window.academic_year_name} academic year

        ## How to access the service

        1. Check if you’ve received an onboarding email from DfE.
        2. If not, ask your school’s DfE Sign-in approver if they’ve received it and can add users.
        3. If no one has received it, confirm with your accredited provider that your school is on the Register trainee teacher service.
        4. For further help see [additional guidance](https://assets.publishing.service.gov.uk/media/67448404e26d6f8ca3cb358d/General_mentor_training_-_additional_guidance.pdf) or [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk)

        ## How to make a claim

        To make a claim, you will need to:

        - Sign in using yourDfE Sign-in account*
        - Claim for ITT general mentors only (if you’re claiming for ECT mentors, [follow this guidance](https://www.gov.uk/guidance/funding-and-eligibility-for-ecf-based-training))
        - Add your mentor(s) by inputting their teacher reference number and date of birth to look up their name in our data
        - Ensure the mentor’s name matches the Teacher Register (update names via [Access Teaching Qualifications](https://www.gov.uk/guidance/access-your-teaching-qualifications) if needed)**

        \\*DfE Sign-in now uses multi-factor authentication. You may need to create a new account with a secure password.
        \\*\\*To update a mentor’s name, submit a change via [Access Teaching Qualifications](https://www.gov.uk/guidance/access-your-teaching-qualifications).

        ## Deadline

        The final claim window for the #{claim_window.academic_year_name} academic year is open now and closes on #{I18n.l(claim_window.ends_on, format: :long)}. Submit your claim before this date to ensure you don’t lose out on funding.

        Kind regards,
        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#your_school_has_signed_in_but_not_claimed" do
    subject(:school_not_signed_in_email) { described_class.your_school_has_signed_in_but_not_claimed(user) }

    let!(:claim_window) { create(:claim_window, :current) }
    let(:hogwarts_eligibility) { build(:eligibility, claim_window:) }
    let(:hogwarts) { build(:claims_school, name: "Hogwarts", eligibilities: [hogwarts_eligibility]) }
    let(:springfield_eligibility) { build(:eligibility, claim_window:) }
    let(:springfield_elementary) { build(:claims_school, name: "Springfield Elementary", eligibilities: [springfield_eligibility]) }
    let(:user) { create(:claims_user, first_name: "Joe", schools: [hogwarts, springfield_elementary], last_signed_in_at: 1.day.ago) }

    it "sends the school not signed in email" do
      expect(school_not_signed_in_email.to).to contain_exactly(user.email)
      expect(school_not_signed_in_email.subject).to eq("Deadline #{I18n.l(claim_window.ends_on, format: :long)}: Claim funding for ITT Mentor training")
      expect(school_not_signed_in_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        The Claim Funding for ITT Mentoring Training digital service launched in April 2025.

        We can see you’ve logged into the service but not submitted a claim - we believe your school is eligible to claim funding for the time your Initial Teacher Training (ITT) mentors spent in training in the #{claim_window.academic_year_name} academic year.

        Your eligible schools include Hogwarts and Springfield Elementary.

        Follow the simple steps below to submit a claim.

        ## Eligibility Criteria

        To claim funding, an ITT mentor must have:

        - Completed up to 20 hours of initial mentor training
        - Mentored at least one trainee during the #{claim_window.academic_year_name} academic year

        ## How to access the service

        1. Check if you’ve received an onboarding email from DfE.
        2. If not, ask your school’s DfE Sign-in approver if they’ve received it and can add users.
        3. If no one has received it, confirm with your accredited provider that your school is on the Register trainee teacher service.
        4. For further help see [additional guidance](https://assets.publishing.service.gov.uk/media/67448404e26d6f8ca3cb358d/General_mentor_training_-_additional_guidance.pdf) or [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk)

        ## How to make a claim

        To make a claim, you will need to:

        - Sign in using yourDfE Sign-in account*
        - Claim for ITT general mentors only (if you’re claiming for ECT mentors, [follow this guidance](https://www.gov.uk/guidance/funding-and-eligibility-for-ecf-based-training))
        - Add your mentor(s) by inputting their teacher reference number and date of birth to look up their name in our data
        - Ensure the mentor’s name matches the Teacher Register (update names via [Access Teaching Qualifications](https://www.gov.uk/guidance/access-your-teaching-qualifications) if needed)**

        \\*DfE Sign-in now uses multi-factor authentication. You may need to create a new account with a secure password.
        \\*\\*To update a mentor’s name, submit a change via [Access Teaching Qualifications](https://www.gov.uk/guidance/access-your-teaching-qualifications).

        ## Deadline

        The final claim window for the #{claim_window.academic_year_name} academic year is open now and closes on #{I18n.l(claim_window.ends_on, format: :long)}. Submit your claim before this date to ensure you don’t lose out on funding.

        Kind regards,
        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#claim_rejected_by_provider" do
    subject(:claim_rejected_by_provider) { described_class.claim_rejected_by_provider(user, claim) }

    let(:user) { create(:claims_user) }
    let(:school) { build(:claims_school) }
    let(:claim) do
      build(:claim, reference: "123", school:, amendment_notification_sent_at: Time.zone.local(2026, 10, 5, 9)).decorate
    end
    let(:mentor_1) { build(:claims_mentor, schools: [school], first_name: "Jane", last_name: "Doe") }
    let(:mentor_2) { build(:claims_mentor, schools: [school], first_name: "John", last_name: "Smith") }
    let(:mentor_training_1) do
      create(:mentor_training,
             :not_assured,
             claim:,
             mentor: mentor_1,
             hours_completed: 20,
             hours_clawed_back: 6,
             reason_not_assured: "ECT Mentor")
    end
    let(:mentor_training_2) do
      create(:mentor_training,
             :not_assured,
             claim:,
             mentor: mentor_2,
             hours_completed: 12,
             hours_clawed_back: 12,
             reason_not_assured: "Mentor not recognised")
    end

    before do
      mentor_training_1
      mentor_training_2
    end

    it "sends the claim amended by provider email" do
      expect(claim_rejected_by_provider.to).to contain_exactly(user.email)
      expect(claim_rejected_by_provider.subject).to eq("Your ITT mentor funding claim has been amended")
      expect(claim_rejected_by_provider.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear #{user.first_name},

        #{claim.provider_name} has amended your initial teacher training (ITT) general mentor funding claim as part of an audit.

        Claim reference: 123

        # Details of the amendments

        Mentor: Jane Doe

        Original hours claimed: 20

        Amended hours: 14

        Reason provided by #{claim.provider_name}: ECT Mentor

        Mentor: John Smith

        Original hours claimed: 12

        Amended hours: 0

        Reason provided by #{claim.provider_name}: Mentor not recognised

        # What you need to do

        If you agree with the amendment, you do not need to do anything.

        If you have questions about the amendment or would like further information, contact #{claim.provider_name} directly.

        If you disagree with the amendment, you must email [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk) with evidence to support your original claim by 4 November 2026.

        If we do not receive evidence by 4 November 2026, the amended claim will remain in place and any excess funding paid as part of the original claim will be recovered.

        We will review any evidence you send and contact you with the outcome.

        Kind regards,

        Claim funding for mentor training team
      EMAIL
    end

    context "when the evidence deadline falls on a weekend" do
      let(:claim) do
        build(:claim, reference: "123", school:, amendment_notification_sent_at: Time.zone.local(2026, 10, 1, 9)).decorate
      end

      it "moves the evidence deadline to the next weekday" do
        expect(claim_rejected_by_provider.body.to_s).to include("by 2 November 2026.")
      end
    end

    context "when the school has not yet been recorded as notified" do
      let(:claim) { build(:claim, reference: "123", school:, amendment_notification_sent_at: nil).decorate }

      it "calculates the evidence deadline from the current date" do
        Timecop.freeze(Time.zone.local(2026, 10, 5, 9)) do
          expect(claim_rejected_by_provider.body.to_s).to include("by 4 November 2026.")
        end
      end
    end
  end

  describe "#claim_rejected_by_provider_reminder" do
    subject(:reminder_email) { described_class.claim_rejected_by_provider_reminder(user, claim) }

    let(:user) { create(:claims_user) }
    let(:school) { build(:claims_school) }
    let(:claim) do
      build(:claim, reference: "123", school:, amendment_notification_sent_at: Time.zone.local(2026, 10, 5, 9)).decorate
    end
    let(:mentor) { build(:claims_mentor, schools: [school], first_name: "Jane", last_name: "Doe") }

    before do
      create(:mentor_training,
             :not_assured,
             claim:,
             mentor:,
             hours_completed: 20,
             hours_clawed_back: 6,
             reason_not_assured: "ECT Mentor")
    end

    it "sends the claim amended by provider reminder email" do
      expect(reminder_email.to).to contain_exactly(user.email)
      expect(reminder_email.subject).to eq("Reminder: your ITT mentor funding claim has been amended")
      expect(reminder_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear #{user.first_name},

        #{claim.provider_name} has amended your initial teacher training (ITT) general mentor funding claim as part of an audit.

        Claim reference: 123

        # Details of the amendments

        Mentor: Jane Doe

        Original hours claimed: 20

        Amended hours: 14

        Reason provided by #{claim.provider_name}: ECT Mentor

        # What you need to do

        If you agree with the amendment, you do not need to do anything.

        If you have questions about the amendment or the reasons provided, contact #{claim.provider_name} directly.

        If you disagree with the amendment, you must email [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk) with evidence to support your original claim by 4 November 2026.

        If we do not receive evidence by 4 November 2026, the amended claim will remain in place and any excess funding paid as part of the original claim will be recovered.

        If you have already sent us evidence, you do not need to send it again.

        Kind regards,

        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#audit_response_period_changed_notification" do
    subject(:period_email) { described_class.audit_response_period_changed_notification(user, claim_window, 30, 18) }

    let(:user) { build(:claims_user, first_name: "Joe") }
    let(:academic_year) { create(:academic_year, starts_on: Date.new(2025, 9, 1), ends_on: Date.new(2026, 8, 31), name: "2025 to 2026") }
    let(:claim_window) do
      create(:claim_window, academic_year:, starts_on: Date.new(2026, 4, 27), ends_on: Date.new(2026, 7, 17), audit_response_days: 10)
    end

    it "tells the user the new audit response period" do
      expect(period_email.to).to contain_exactly(user.email)
      expect(period_email.subject).to eq("The time to respond to an audit has changed")
      expect(period_email.body.to_s.squish).to include(
        "for the 2025 to 2026 claim window (27 April 2026 to 17 July 2026)",
        "will now give schools and providers 18 days to respond. This was previously 30 days.",
        "If a claim has already been audited, the deadline for that audit has not changed.",
      )
    end
  end

  describe "#claim_amendment_evidence_deadline_passed_notification" do
    subject(:deadline_email) { described_class.claim_amendment_evidence_deadline_passed_notification(user, claim) }

    let(:user) { build(:claims_user, first_name: "Joe") }
    let(:claim) do
      build(:claim, reference: "123", amendment_notification_sent_at: Time.zone.local(2026, 10, 5, 9))
    end

    it "sends the evidence deadline update" do
      expect(deadline_email.to).to contain_exactly(user.email)
      expect(deadline_email.subject).to eq("Update on your amended ITT mentor funding claim")
      expect(deadline_email.body.to_s.squish).to eq(<<~EMAIL.squish)
        Dear Joe,

        We previously contacted you because #{claim.provider_name} amended your initial teacher training (ITT) general mentor funding claim following an audit.

        Claim reference: 123

        School name: #{claim.school_name}

        The deadline to send us evidence supporting your original claim was 4 November 2026. That deadline has now passed, and we cannot accept any further evidence.

        If you did not submit evidence by the deadline, the amendment made by #{claim.provider_name} will remain in place. Any excess funding paid as part of the original claim will be recovered.

        If you sent evidence by the deadline, you do not need to send it again. We will review it and contact you with the outcome.

        Kind regards,
        Claim funding for mentor training team
      EMAIL
    end
  end

  describe "#your_school_is_eligible_to_claim" do
    subject(:eligibility_email) { described_class.your_school_is_eligible_to_claim(user, school) }

    let(:user) { create(:claims_user, first_name: "Joe") }
    let(:school) { create(:claims_school, name: "Shelbyville Elementary") }

    it "sends the eligibility email" do
      expect(eligibility_email.to).to contain_exactly(user.email)
      expect(eligibility_email.subject).to eq("Onboarding update to Claim funding for mentor training")
      expect(eligibility_email.body).to have_text <<~EMAIL
        Dear Joe,

        You have been onboarded to the Claim funding for mentor training service to submit claims for initial teacher training (ITT) general mentor funding for the academic year 2025/26.

        If you are not the right person in your organisation to submit funding claims for ITT general mentor training, please:
        - access the service using DfE sign-in and add an appropriate colleague in the Users section
        - forward this email to the appropriate colleague after adding them as a user

        Shelbyville Elementary has been added to the service because an accredited ITT provider has informed DfE that one or more trainee teachers have undertaken a school placement there during academic year 2025/26.

        The claim window to submit claims for ITT general mentor training for academic year 2025/26 will open on Monday 27 April 2026.

        Sign in using DfE sign-in:

        If your colleague needs to create a DfE sign-in account, they can do this after clicking "Sign in using DfE sign-in". After creating a DfE sign-in, they can return to this email to access the service.

        [http://claims.localhost/sign-in?utm_campaign=school&utm_medium=notification&utm_source=email](http://claims.localhost/sign-in?utm_campaign=school&utm_medium=notification&utm_source=email)

        Prior to submitting claims, schools must confirm the correct number of training hours you are claiming with the relevant provider, as they may be asked to provide evidence to support this claim.

        If you have any questions or feedback, please contact the team at [ittmentor.funding@education.gov.uk](mailto:ittmentor.funding@education.gov.uk).
      EMAIL
    end

    context "when HostingEnvironment.env is 'production'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("production")
      end

      it "does not prepend the hosting environment to the subject" do
        expect(eligibility_email.subject).to eq("Onboarding update to Claim funding for mentor training")
      end
    end

    context "when HostingEnvironment.env is 'staging'" do
      before do
        allow(HostingEnvironment).to receive(:env).and_return("staging")
      end

      it "prepends the hosting environment to the subject" do
        expect(eligibility_email.subject).to eq("[STAGING] Onboarding update to Claim funding for mentor training")
      end
    end
  end

  describe "delivery scheduling" do
    include ActiveJob::TestHelper

    subject(:message_delivery) { described_class.user_membership_destroyed_notification(user, organisation) }

    let(:user) { create(:claims_user) }
    let(:organisation) { create(:claims_school) }
    let(:next_working_day) { Date.parse("2026-03-17") }

    before do
      allow(BankHoliday).to receive(:is_bank_holiday?).with(Date.current).and_return(is_bank_holiday)
      allow(BankHoliday).to receive(:next_working_day).with(Date.current).and_return(next_working_day)
      clear_enqueued_jobs
    end

    context "when today is not a bank holiday" do
      let(:is_bank_holiday) { false }

      it "enqueues the mail immediately" do
        expect {
          message_delivery.deliver_later
        }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with(
          "Claims::UserMailer",
          "user_membership_destroyed_notification",
          "deliver_now",
          args: [user, organisation],
        )
      end
    end

    context "when today is a bank holiday" do
      let(:is_bank_holiday) { true }

      it "reschedules the mail to the next working day" do
        expect {
          message_delivery.deliver_later
        }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with(
          "Claims::UserMailer",
          "user_membership_destroyed_notification",
          "deliver_now",
          args: [user, organisation],
        ).at(next_working_day.beginning_of_day)
      end
    end
  end
end
