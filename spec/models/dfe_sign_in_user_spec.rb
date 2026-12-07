require "rails_helper"

describe DfESignInUser do
  describe ".begin_session!" do
    it "creates a new session for dfe user details" do
      Timecop.freeze do
        session = {}
        omniauth_payload = {
          "info" => {
            "first_name" => "Example",
            "last_name" => "User",
            "email" => "example_user@example.com",
          },
          "uid" => "123",
          "dfe_sign_in_uid" => "123",
          "credentials" => { "id_token" => "123" },
          "provider" => "dfe",
        }
        described_class.begin_session!(session, omniauth_payload)

        expect(session).to eq(
          {
            "dfe_sign_in_user" => {
              "first_name" => "Example",
              "last_name" => "User",
              "email" => "example_user@example.com",
              "dfe_sign_in_uid" => "123",
              "last_active_at" => Time.current,
              "id_token" => "123",
              "provider" => "dfe",
            },
          },
        )
      end
    end
  end

  describe ".load_from_session" do
    it "returns a DfESignInUser with details stored in the session" do
      session = {
        "dfe_sign_in_user" => {
          "first_name" => "Example",
          "last_name" => "User",
          "email" => "example_user@example.com",
          "last_active_at" => 1.hour.ago,
          "dfe_sign_in_uid" => "123",
          "id_token" => "123",
          "provider" => "dfe",
        },
      }
      dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

      expect(dfe_sign_in_user).not_to be_nil
      expect(dfe_sign_in_user.first_name).to eq("Example")
      expect(dfe_sign_in_user.last_name).to eq("User")
      expect(dfe_sign_in_user.email).to eq("example_user@example.com")
      expect(dfe_sign_in_user.dfe_sign_in_uid).to eq("123")
      expect(dfe_sign_in_user.id_token).to eq("123")
      expect(dfe_sign_in_user.provider).to eq("dfe")
    end

    context "when last_active_at is older than 2 hours" do
      it "returns nil" do
        session = {
          "dfe_sign_in_user" => {
            "last_active_at" => 3.hours.ago,
          },
        }
        dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

        expect(dfe_sign_in_user).to be_nil
      end
    end
  end

  describe "#logout_url" do
    context "when dfe sign in on" do
      it "returns the dfe logout url" do
        session = {
          "dfe_sign_in_user" => {
            "first_name" => "Example",
            "last_name" => "User",
            "email" => "example_user@example.com",
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => "123",
            "id_token" => "123",
            "provider" => "dfe",
          },
        }
        dfe_sign_in_user = described_class.load_from_session(session, service: :claims)
        request = instance_double(ActionDispatch::Request, base_url: "dfe_url")

        expect(dfe_sign_in_user.logout_url(request)).to eq(
          "https://dev-oidc.signin.education.gov.uk/session/end?id_token_hint="\
          "123&post_logout_redirect_uri=dfe_url%2Fauth%2Fdfe%2Fsign-out",
        )
      end
    end

    context "when dfe sign in off" do
      it "returns the developer sign out" do
        session = {
          "dfe_sign_in_user" => {
            "first_name" => "Example",
            "last_name" => "User",
            "email" => "example_user@example.com",
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => "123",
            "id_token" => "123",
            "provider" => nil,
          },
        }
        dfe_sign_in_user = described_class.load_from_session(session, service: :claims)
        request = instance_double(ActionDispatch::Request, base_url: "dfe_url")

        expect(dfe_sign_in_user.logout_url(request)).to eq("/auth/developer/sign-out")
      end
    end
  end

  describe "#provider_user" do
    def sign_in_user_for(user, service: :claims)
      described_class.new(
        email: user.email,
        dfe_sign_in_uid: user.dfe_sign_in_uid,
        first_name: user.first_name,
        last_name: user.last_name,
        service:,
      )
    end

    it "returns the Claims::ProviderUser sharing the email or DfE Sign In uid" do
      claims_user = create(:claims_user)
      provider_user = create(:claims_provider_user, email: claims_user.email, dfe_sign_in_uid: claims_user.dfe_sign_in_uid)

      expect(sign_in_user_for(claims_user).provider_user).to eq provider_user
    end

    it "returns nil when there is no matching Claims::ProviderUser" do
      claims_user = create(:claims_user)
      create(:claims_provider_user)

      expect(sign_in_user_for(claims_user).provider_user).to be_nil
    end

    it "matches on uid when the record has one, even if the email differs" do
      claims_user = create(:claims_user)
      provider_user = create(:claims_provider_user, email: "changed@example.com", dfe_sign_in_uid: claims_user.dfe_sign_in_uid)

      expect(sign_in_user_for(claims_user).provider_user).to eq provider_user
    end

    it "falls back to email when the record has no uid yet" do
      claims_user = create(:claims_user)
      provider_user = create(:claims_provider_user, email: claims_user.email, dfe_sign_in_uid: nil)

      expect(sign_in_user_for(claims_user).provider_user).to eq provider_user
    end

    it "does not match on email when the record has a different uid" do
      claims_user = create(:claims_user)
      create(:claims_provider_user, email: claims_user.email, dfe_sign_in_uid: "another-persons-uid")

      expect(sign_in_user_for(claims_user).provider_user).to be_nil
    end

    it "prefers a uid match over an email-only match" do
      claims_user = create(:claims_user)
      create(:claims_provider_user, email: claims_user.email, dfe_sign_in_uid: nil, created_at: 1.day.ago)
      uid_match = create(:claims_provider_user, email: "other@example.com", dfe_sign_in_uid: claims_user.dfe_sign_in_uid)

      expect(sign_in_user_for(claims_user).provider_user).to eq uid_match
    end

    it "only matches records with no uid by email when the sign in has no uid" do
      claims_user = create(:claims_user)
      create(:claims_provider_user, email: claims_user.email, dfe_sign_in_uid: "some-uid")
      no_uid = create(:claims_provider_user, email: "no.uid@example.com", dfe_sign_in_uid: nil)

      sign_in = described_class.new(email: "no.uid@example.com", dfe_sign_in_uid: nil, first_name: "A", last_name: "B", service: :claims)
      expect(sign_in.provider_user).to eq no_uid
      expect(described_class.new(email: claims_user.email, dfe_sign_in_uid: nil, first_name: "A", last_name: "B", service: :claims).provider_user).to be_nil
    end

    it "ignores a discarded Claims::ProviderUser" do
      claims_user = create(:claims_user)
      create(:claims_provider_user, :discarded, email: claims_user.email, dfe_sign_in_uid: claims_user.dfe_sign_in_uid)

      expect(sign_in_user_for(claims_user).provider_user).to be_nil
    end

    it "ignores a Claims::ProviderUser belonging to someone else" do
      claims_user = create(:claims_user)
      create(:claims_provider_user, email: "someone.else@example.com", dfe_sign_in_uid: "someone-else")

      expect(sign_in_user_for(claims_user).provider_user).to be_nil
    end

    it "returns nil for the placements service" do
      placements_user = create(:placements_user)
      create(:claims_provider_user, email: placements_user.email)

      expect(sign_in_user_for(placements_user, service: :placements).provider_user).to be_nil
    end
  end

  describe "#user" do
    it "does not match an established user by email when the uid differs" do
      claims_user = create(:claims_user, dfe_sign_in_uid: "original-uid")

      sign_in_user = described_class.new(
        email: claims_user.email,
        dfe_sign_in_uid: "other-uid",
        first_name: "A",
        last_name: "B",
        service: :claims,
      )

      expect(sign_in_user.user).to be_nil
    end

    describe "claims service" do
      it "returns the current Claims::User" do
        claims_user = create(:claims_user)

        session = {
          "dfe_sign_in_user" => {
            "first_name" => claims_user.first_name,
            "last_name" => claims_user.last_name,
            "email" => claims_user.email,
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => claims_user.dfe_sign_in_uid,
            "id_token" => "123",
            "provider" => nil,
          },
        }

        dfe_sign_in_user = described_class.load_from_session(session, service: :claims)

        expect(dfe_sign_in_user.user).to eq claims_user
        expect(dfe_sign_in_user.user).to be_a Claims::User
      end

      it "returns a Claims::SupportUser for support users" do
        support_user = create(:claims_support_user)

        session = {
          "dfe_sign_in_user" => {
            "first_name" => support_user.first_name,
            "last_name" => support_user.last_name,
            "email" => support_user.email,
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => support_user.dfe_sign_in_uid,
            "id_token" => "123",
            "provider" => nil,
          },
        }

        dfe_sign_in_user = described_class.load_from_session(session, service: :claims)

        expect(dfe_sign_in_user.user.id).to eq support_user.id
        expect(dfe_sign_in_user.user).to be_a Claims::SupportUser
      end

      context "with DFE provider" do
        it "returns the current Claims::User by dfe_sign_in_uid" do
          claims_user = create(:claims_user)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => claims_user.first_name,
              "last_name" => claims_user.last_name,
              "email" => "test@email.com",
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => claims_user.dfe_sign_in_uid,
              "id_token" => "123",
              "provider" => "dfe",
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :claims)

          expect(dfe_sign_in_user.user).to eq claims_user
          expect(dfe_sign_in_user.user).to be_a Claims::User
        end

        it "returns the current Claims::User by email" do
          claims_user = create(:claims_user, dfe_sign_in_uid: nil)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => claims_user.first_name,
              "last_name" => claims_user.last_name,
              "email" => claims_user.email,
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => "123",
              "id_token" => "123",
              "provider" => nil,
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :claims)

          expect(dfe_sign_in_user.user).to eq claims_user
          expect(dfe_sign_in_user.user).to be_a Claims::User
        end

        it "returns a Claims::SupportUser for support users" do
          support_user = create(:claims_support_user)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => support_user.first_name,
              "last_name" => support_user.last_name,
              "email" => support_user.email,
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => support_user.dfe_sign_in_uid,
              "id_token" => "123",
              "provider" => nil,
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :claims)

          expect(dfe_sign_in_user.user.id).to eq support_user.id
          expect(dfe_sign_in_user.user).to be_a Claims::SupportUser
        end
      end
    end

    describe "placements service" do
      it "returns the current Placements::User" do
        placements_user = create(:placements_user)

        session = {
          "dfe_sign_in_user" => {
            "first_name" => placements_user.first_name,
            "last_name" => placements_user.last_name,
            "email" => placements_user.email,
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => placements_user.dfe_sign_in_uid,
            "id_token" => "123",
            "provider" => nil,
          },
        }

        dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

        expect(dfe_sign_in_user.user).to eq placements_user
        expect(dfe_sign_in_user.user).to be_a Placements::User
      end

      it "returns a Placements::SupportUser for support users" do
        support_user = create(:placements_support_user)

        session = {
          "dfe_sign_in_user" => {
            "first_name" => support_user.first_name,
            "last_name" => support_user.last_name,
            "email" => support_user.email,
            "last_active_at" => 1.hour.ago,
            "dfe_sign_in_uid" => support_user.dfe_sign_in_uid,
            "id_token" => "123",
            "provider" => nil,
          },
        }

        dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

        expect(dfe_sign_in_user.user.id).to eq support_user.id
        expect(dfe_sign_in_user.user).to be_a Placements::SupportUser
      end

      context "with DFE provider" do
        it "returns the current Placements::User by dfe_sign_in_uid" do
          placements_user = create(:placements_user)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => placements_user.first_name,
              "last_name" => placements_user.last_name,
              "email" => "test@email.com",
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => placements_user.dfe_sign_in_uid,
              "id_token" => "123",
              "provider" => "dfe",
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

          expect(dfe_sign_in_user.user).to eq placements_user
          expect(dfe_sign_in_user.user).to be_a Placements::User
        end

        it "returns the current Placements::User by email" do
          placements_user = create(:placements_user, dfe_sign_in_uid: nil)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => placements_user.first_name,
              "last_name" => placements_user.last_name,
              "email" => placements_user.email,
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => "123",
              "id_token" => "123",
              "provider" => "dfe",
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

          expect(dfe_sign_in_user.user).to eq placements_user
          expect(dfe_sign_in_user.user).to be_a Placements::User
        end

        it "returns a Placements::SupportUser for support users" do
          support_user = create(:placements_support_user)

          session = {
            "dfe_sign_in_user" => {
              "first_name" => support_user.first_name,
              "last_name" => support_user.last_name,
              "email" => support_user.email,
              "last_active_at" => 1.hour.ago,
              "dfe_sign_in_uid" => support_user.dfe_sign_in_uid,
              "id_token" => "123",
              "provider" => "dfe",
            },
          }

          dfe_sign_in_user = described_class.load_from_session(session, service: :placements)

          expect(dfe_sign_in_user.user.id).to eq support_user.id
          expect(dfe_sign_in_user.user).to be_a Placements::SupportUser
        end
      end
    end

    describe "when one record matches the uid and another of the same type matches the email" do
      def sign_in_user_with(email:, dfe_sign_in_uid:, service:)
        described_class.new(email:, dfe_sign_in_uid:, first_name: "Anne", last_name: "Wilson", service:)
      end

      it "returns the Claims::User matching the uid" do
        create(:claims_user, email: "anne.new@example.com", dfe_sign_in_uid: nil)
        uid_match = create(:claims_user, email: "anne.old@example.com", dfe_sign_in_uid: "anne-uid")

        sign_in_user = sign_in_user_with(email: "anne.new@example.com", dfe_sign_in_uid: "anne-uid", service: :claims)

        expect(sign_in_user.user).to eq uid_match
      end

      it "returns the same Claims::User as #school_user" do
        create(:claims_user, email: "anne.new@example.com", dfe_sign_in_uid: nil)
        create(:claims_user, email: "anne.old@example.com", dfe_sign_in_uid: "anne-uid")

        sign_in_user = sign_in_user_with(email: "anne.new@example.com", dfe_sign_in_uid: "anne-uid", service: :claims)

        expect(sign_in_user.user).to eq sign_in_user.school_user
      end

      it "returns the Placements::User matching the uid" do
        create(:placements_user, email: "anne.new@example.com", dfe_sign_in_uid: nil)
        uid_match = create(:placements_user, email: "anne.old@example.com", dfe_sign_in_uid: "anne-uid")

        sign_in_user = sign_in_user_with(email: "anne.new@example.com", dfe_sign_in_uid: "anne-uid", service: :placements)

        expect(sign_in_user.user).to eq uid_match
      end

      it "still returns a support user ahead of a uid match of another type" do
        create(:claims_user, email: "anne.old@example.com", dfe_sign_in_uid: "anne-uid")
        support_user = create(:claims_support_user, email: "anne.wilson@education.gov.uk", dfe_sign_in_uid: nil)

        sign_in_user = sign_in_user_with(email: "anne.wilson@education.gov.uk", dfe_sign_in_uid: "anne-uid", service: :claims)

        expect(sign_in_user.user).to eq support_user
      end
    end
  end

  describe ".end_session" do
    it "clears the session" do
      session = {
        "dfe_sign_in_user" => {
          "first_name" => "Example",
          "last_name" => "User",
          "email" => "example_user@example.com",
          "last_active_at" => 1.hour.ago,
          "dfe_sign_in_uid" => "123",
          "id_token" => "123",
          "provider" => nil,
        },
      }

      described_class.end_session!(session)

      expect(session).to eq({})
    end
  end
end
