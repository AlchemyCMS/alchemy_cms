# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Pictures served by Dragonfly", type: :request, if: Alchemy.storage_adapter.dragonfly? do
  context "for an SVG picture" do
    let(:picture) { create(:alchemy_picture, image_file: fixture_file_upload("icon.svg", "image/svg+xml")) }

    it "forces a download and keeps the file name" do
      get picture.url
      expect(response).to have_http_status(:ok)
      expect(response.headers["content-type"]).to eq("image/svg+xml")
      expect(response.headers["content-disposition"]).to start_with("attachment")
      expect(response.headers["content-disposition"]).to include('filename="')
    end
  end

  context "for a raster picture" do
    let(:picture) { create(:alchemy_picture) }

    it "is served inline" do
      get picture.image_file.url
      expect(response).to have_http_status(:ok)
      expect(response.headers["content-disposition"]).not_to include("attachment")
    end
  end
end
