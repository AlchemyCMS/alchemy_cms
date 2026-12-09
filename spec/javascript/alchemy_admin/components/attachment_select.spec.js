import { renderComponent } from "./component.helper"

import "alchemy_admin/components/attachment_select"

describe("alchemy-attachment-select", () => {
  /**
   * @type {HTMLElement | undefined}
   */
  let component = undefined

  beforeEach(() => {
    const html = `
      <alchemy-attachment-select>
        <input type="text">
      </alchemy-attachment-select>
    `
    component = renderComponent("alchemy-attachment-select", html)
  })

  const attachment = { name: "manual.pdf", icon_css_class: "file-pdf" }

  it("describes an option with the file type icon and the name", () => {
    expect(component._entry(attachment, "man")).toEqual({
      icon: "file-pdf",
      primary: "<em>man</em>ual.pdf"
    })
  })

  it("describes the selected item with the icon and the name", () => {
    expect(component._selectedEntry(attachment)).toEqual({
      icon: "file-pdf",
      primary: "manual.pdf"
    })
  })

  it("escapes the name of the selected item", () => {
    const entry = component._selectedEntry({
      name: "<img src=x onerror=alert(1)>",
      icon_css_class: "file-pdf"
    })
    expect(entry.primary).toEqual("&lt;img src=x onerror=alert(1)&gt;")
  })
})
