require "rails_helper"

describe Claims::Payment::ResendEmail do
  subject(:resend_email) { described_class.call(payment:) }

  let(:payment) { create(:claims_payment) }

  describe "#call" do
    it "enqueues the delivery of an email" do
      expect { resend_email }.to enqueue_mail(Claims::PaymentMailer, :resend_payment_created_notification).once
    end

    it "makes the payment available to download again" do
      payment.update!(downloaded_at: Time.current)

      resend_email

      expect(payment.reload.downloaded?).to be(false)
    end
  end
end
