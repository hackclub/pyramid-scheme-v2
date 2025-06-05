require 'rails_helper'

RSpec.describe "Posters", type: :request do
  describe "GET /index" do
    it "returns http success" do
      get "/posters/index"
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /new" do
    it "returns http success" do
      get "/posters/new"
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /create" do
    it "returns http success" do
      get "/posters/create"
      expect(response).to have_http_status(:success)
    end
  end

  describe "GET /show" do
    it "returns http success" do
      get "/posters/show"
      expect(response).to have_http_status(:success)
    end
  end

end
