# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Requesting a password reset" do
  let(:user) { create(:alchemy_admin_user) }
  let(:mail_body) { ActionMailer::Base.deliveries.last.body.to_s }

  before { ActionMailer::Base.deliveries.clear }

  %w[Host X-Forwarded-Host].each do |header|
    it "does not use a forged #{header} header for the link in the mail" do
      post "/admin/passwords",
        params: {user: {email: user.email}},
        headers: {header => "attacker.example"}

      expect(mail_body).to include("http://test.com/admin/passwords/#{user.id}/edit/")
      expect(mail_body).not_to include("attacker.example")
    end
  end
end
