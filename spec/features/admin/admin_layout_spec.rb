# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Admin layout", type: :system do
  let(:user) { create(:alchemy_dummy_user, :as_admin, name: "Joe User") }

  before do
    authorize_user(user)
  end

  it "has controller and action name as body class" do
    visit admin_path
    expect(page).to have_selector("body.dashboard.index")
  end

  it "exports its JavaScript API instead of defining a global", :js do
    visit admin_path
    # WebDriver scripts ignore the page's import map, a module script in the page does not.
    # It needs the page's nonce to pass the admin's content security policy.
    page.execute_script(<<~JS)
      const script = document.createElement("script")
      script.type = "module"
      script.nonce = document.querySelector("script[nonce]").nonce
      script.textContent = `
        import * as api from "alchemy_admin"
        document.body.dataset.alchemyAdminExports = Object.keys(api).join(" ")
      `
      document.body.append(script)
    JS
    expect(page).to have_css("body[data-alchemy-admin-exports]")
    exports = find("body")["data-alchemy-admin-exports"].split
    expect(exports).to include(
      "translate", "growl", "LinkDialog", "currentDialog", "closeCurrentDialog",
      "pleaseWaitOverlay", "Spinner", "FixedElements", "reloadPreview"
    )
    expect(page.evaluate_script("typeof window.Alchemy")).to eq("undefined")
  end
end
