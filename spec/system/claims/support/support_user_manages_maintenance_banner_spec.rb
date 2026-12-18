require "rails_helper"

RSpec.describe "Support user manages the maintenance banner", service: :claims, type: :system do
  scenario do
    given_i_am_signed_in_as_a_claims_support_user
    when_i_open_maintenance_banner_settings
    then_the_banner_is_off

    when_i_enable_the_banner_without_text
    then_i_see_validation_errors

    when_i_configure_and_enable_the_banner
    then_i_see_the_enabled_banner

    when_i_change_the_banner_text
    then_i_see_only_the_updated_banner

    when_i_disable_the_banner
    then_the_banner_is_hidden_and_the_text_is_retained

    when_i_enable_the_banner_again
    then_i_see_only_the_updated_banner

    when_i_start_a_signed_out_session
    then_the_banner_is_visible_before_sign_in
  end

  private

  def when_i_open_maintenance_banner_settings
    click_on "Settings"
    click_on "Manage maintenance banner"
  end

  def then_the_banner_is_off
    expect(page).to have_title("Maintenance banner - Claim funding for mentor training - GOV.UK")
    expect(page).to have_h1("Maintenance banner")
    expect(page).to have_checked_field("Off")
    expect(page).to have_no_css("#maintenance-banner-title")
  end

  def when_i_enable_the_banner_without_text
    choose "On"
    click_on "Update maintenance banner"
  end

  def then_i_see_validation_errors
    expect(page).to have_title("Error: Maintenance banner - Claim funding for mentor training - GOV.UK")
    expect(page).to have_validation_error("Enter a banner heading")
    expect(page).to have_validation_error("Enter banner body text")
  end

  def when_i_configure_and_enable_the_banner
    fill_in "Banner heading", with: "Planned maintenance"
    fill_in "Banner body", with: "The service will be unavailable tonight."
    click_on "Update maintenance banner"
  end

  def then_i_see_the_enabled_banner
    expect(page).to have_success_banner("Maintenance banner updated")
    expect(page).to have_css("#maintenance-banner-title", exact_text: "Important")
    expect(page).to have_css(".govuk-notification-banner__content .govuk-notification-banner__heading", exact_text: "Planned maintenance")
    expect(page).to have_paragraph("The service will be unavailable tonight.")
    expect(page).to have_checked_field("On")
  end

  def when_i_change_the_banner_text
    fill_in "Banner heading", with: "Service maintenance"
    fill_in "Banner body", with: "The service will be back tomorrow."
    click_on "Update maintenance banner"
  end

  def then_i_see_only_the_updated_banner
    expect(page).to have_css("#maintenance-banner-title", exact_text: "Important", count: 1)
    expect(page).to have_css(".govuk-notification-banner__content .govuk-notification-banner__heading", exact_text: "Service maintenance", count: 1)
    expect(page).to have_paragraph("The service will be back tomorrow.")
    expect(page).to have_no_text("Planned maintenance")
    expect(Claims::MaintenanceBanner.count).to eq(1)
  end

  def when_i_disable_the_banner
    choose "Off"
    click_on "Update maintenance banner"
  end

  def then_the_banner_is_hidden_and_the_text_is_retained
    expect(page).to have_success_banner("Maintenance banner updated")
    expect(page).to have_no_css("#maintenance-banner-title")
    expect(page).to have_field("Banner heading", with: "Service maintenance")
    expect(page).to have_field("Banner body", with: "The service will be back tomorrow.")
    expect(page).to have_checked_field("Off")
  end

  def when_i_enable_the_banner_again
    choose "On"
    click_on "Update maintenance banner"
  end

  def when_i_start_a_signed_out_session
    Capybara.reset_sessions!
    visit sign_in_path
  end

  def then_the_banner_is_visible_before_sign_in
    expect(page).to have_button("Sign in using DfE Sign In")
    expect(page).to have_css("#maintenance-banner-title", exact_text: "Important")
    expect(page).to have_css(".govuk-notification-banner__content .govuk-notification-banner__heading", exact_text: "Service maintenance")
    expect(page).to have_paragraph("The service will be back tomorrow.")
  end
end
