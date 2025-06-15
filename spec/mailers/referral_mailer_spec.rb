require "rails_helper"

RSpec.describe ReferralMailer, type: :mailer do
  describe "new_signup_summary" do
    let(:mail) { ReferralMailer.new_signup_summary }

    it "renders the headers" do
      expect(mail.subject).to eq("New signup summary")
      expect(mail.to).to eq(["to@example.org"])
      expect(mail.from).to eq(["from@example.com"])
    end

    it "renders the body" do
      expect(mail.body.encoded).to match("Hi")
    end
  end

  describe "qualified_signup_summary" do
    let(:mail) { ReferralMailer.qualified_signup_summary }

    it "renders the headers" do
      expect(mail.subject).to eq("Qualified signup summary")
      expect(mail.to).to eq(["to@example.org"])
      expect(mail.from).to eq(["from@example.com"])
    end

    it "renders the body" do
      expect(mail.body.encoded).to match("Hi")
    end
  end

end
