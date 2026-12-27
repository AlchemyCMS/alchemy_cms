import ClipboardJS from "clipboard"
import "alchemy_admin/components/clipboard_button"
import { renderComponent } from "./component.helper"

describe("alchemy-clipboard-button", () => {
  it("initializes and destroys a ClipboardJS instance", () => {
    const button = renderComponent(
      "alchemy-clipboard-button",
      `<alchemy-clipboard-button content="Copy me"></alchemy-clipboard-button>`
    )
    expect(button.clipboard).toBeInstanceOf(ClipboardJS)
    expect(button.clipboard.text()).toBe("Copy me")

    const destroy = vi.spyOn(button.clipboard, "destroy")
    button.remove()
    expect(destroy).toHaveBeenCalled()
  })
})
