# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin hotkeys", type: :system, js: true do
  let!(:a_page) { create(:alchemy_page, name: "Hotkey Page") }

  before do
    authorize_user(:as_admin)
  end

  it "opens the new element dialog after a Turbo visit to the page editor" do
    visit alchemy.admin_pages_path
    page.execute_script("window.withoutPageReload = true")
    click_link "Hotkey Page"

    expect(page).to have_selector("turbo-frame#alchemy_elements_window[complete]")
    expect(page.evaluate_script("window.withoutPageReload")).to be(true)

    find("body").send_keys([:alt, "n"])

    within("dialog") do
      expect(page).to have_select("element[name]", visible: :all)
    end
  end
end
