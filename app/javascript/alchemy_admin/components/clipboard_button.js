import ClipboardJS from "clipboard"
import { growl } from "alchemy_admin/growler"

class ClipboardButton extends HTMLElement {
  connectedCallback() {
    this.innerHTML = '<alchemy-icon name="clipboard"></alchemy-icon>'

    this.clipboard = new ClipboardJS(this, {
      // A modal dialog makes the body inert, so the temporary textarea
      // ClipboardJS copies from must be placed inside the dialog.
      container: this.closest("dialog") ?? document.body,
      text: () => {
        return this.getAttribute("content")
      }
    })

    this.clipboard.on("success", () => {
      growl(this.getAttribute("success-text"))
    })
  }

  disconnectedCallback() {
    this.clipboard.destroy()
  }
}

customElements.define("alchemy-clipboard-button", ClipboardButton)
