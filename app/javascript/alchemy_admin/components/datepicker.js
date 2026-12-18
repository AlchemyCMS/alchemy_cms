import { translate, currentLocale } from "alchemy_admin/i18n"
import flatpickr from "flatpickr"
import { computePosition, flip, offset, shift } from "@floating-ui/dom"

const locale = currentLocale()

class Datepicker extends HTMLElement {
  // Load the locales for flatpickr before setting it up.
  async connectedCallback() {
    // English is the default locale for flatpickr, so we don't need to load it
    if (locale !== "en") {
      await import(`flatpickr/${locale}.js`)
    }
    // Bail out if the element was disconnected while the locale was loading.
    // Otherwise flatpickr would leak a calendar onto a detached input.
    if (!this.isConnected) return

    this.flatpickr = flatpickr(this.inputField, this.flatpickrOptions)
  }

  disconnectedCallback() {
    this.flatpickr?.destroy()
  }

  get flatpickrOptions() {
    const enableTime = /time/.test(this.inputType)
    const options = {
      // alchemy_i18n supports `zh_CN` etc., but flatpickr only has two-letter codes (`zh`)
      locale: locale.slice(0, 2),
      altInput: true,
      altFormat: translate(`formats.${this.inputType}`),
      altInputClass: "flatpickr-input",
      enableTime,
      noCalendar: this.inputType === "time",
      time_24hr: translate("formats.time_24hr"),
      onValueUpdate(_selectedDates, _dateStr, instance) {
        instance.element
          .closest("alchemy-element-editor")
          ?.setDirty(this.inputField)
      }
    }

    if (enableTime) {
      options.dateFormat = "Z"
    }

    // A native modal dialog sits in the top layer and makes everything outside
    // of it inert, so the calendar has to live inside the dialog. Flatpickr's
    // own positioning assumes the calendar is placed relative to the document.
    const dialog = this.closest("dialog")
    if (dialog) {
      options.appendTo = dialog
      options.position = positionCalendar
    }

    return options
  }

  get inputField() {
    return this.querySelector("input")
  }

  get inputType() {
    return this.getAttribute("input-type") || "date"
  }
}

async function positionCalendar(instance, customElement) {
  const calendar = instance.calendarContainer
  const { x, y, placement } = await computePosition(
    customElement || instance._positionElement,
    calendar,
    {
      placement: "bottom-start",
      middleware: [offset(2), flip(), shift({ padding: 8 })]
    }
  )
  calendar.classList.toggle("arrowTop", placement.startsWith("bottom"))
  calendar.classList.toggle("arrowBottom", placement.startsWith("top"))
  Object.assign(calendar.style, { left: `${x}px`, top: `${y}px` })
}

customElements.define("alchemy-datepicker", Datepicker)
