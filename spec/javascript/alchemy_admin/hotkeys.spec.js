import { vi } from "vitest"
import key from "keymaster"
import hotkeys from "alchemy_admin/hotkeys"
import "alchemy_admin/components/list_filter"

// Use the real library instead of the mock from the setup file.
vi.unmock("keymaster")

function press(keyCode, modifiers = {}) {
  const event = new KeyboardEvent("keydown", { bubbles: true, ...modifiers })
  Object.defineProperty(event, "keyCode", { value: keyCode })
  document.body.dispatchEvent(event)
}

describe("hotkeys", () => {
  beforeEach(() => {
    key.setScope("all")
  })

  it("clicks elements with a data-alchemy-hotkey", () => {
    document.body.innerHTML = `<button data-alchemy-hotkey="alt+n"></button>`
    const onClick = vi.fn()
    document.querySelector("button").addEventListener("click", onClick)

    hotkeys()
    press(78, { altKey: true })

    expect(onClick).toHaveBeenCalledTimes(1)
  })

  it("unbinds the hotkeys of the previous page while the search scope is active", () => {
    const clicks = []
    const renderPage = (name) => {
      document.body.innerHTML = `
        <input class="search_input_field">
        <button data-alchemy-hotkey="alt+n">${name}</button>
      `
      document.body
        .querySelector("button")
        .addEventListener("click", () => clicks.push(name))
    }

    renderPage("page1")
    hotkeys()
    press(70, { altKey: true })
    expect(key.getScope()).toEqual("search")

    renderPage("page2")
    hotkeys()
    press(78, { altKey: true })

    expect(clicks).toEqual(["page2"])
  })

  describe("in a turbo frame that loads after the page", () => {
    let clicks

    function loadFrame(name) {
      let frame = document.querySelector("turbo-frame")
      if (!frame) {
        frame = document.createElement("turbo-frame")
        document.body.append(frame)
      }
      frame.innerHTML = `<button data-alchemy-hotkey="alt+x">${name}</button>`
      frame
        .querySelector("button")
        .addEventListener("click", () => clicks.push(name))
      frame.dispatchEvent(
        new CustomEvent("turbo:frame-load", { bubbles: true })
      )
    }

    beforeEach(() => {
      clicks = []
      document.body.innerHTML = ""
      hotkeys()
    })

    it("binds the hotkeys of the frame", () => {
      loadFrame("frame")
      press(88, { altKey: true })

      expect(clicks).toEqual(["frame"])
    })

    it("does not click the buttons of a previous frame load", () => {
      loadFrame("frame1")
      loadFrame("frame2")
      press(88, { altKey: true })

      expect(clicks).toEqual(["frame2"])
    })
  })

  describe("on a page without search fields but a list filter using alt+f", () => {
    function renderListFilter() {
      document.body.insertAdjacentHTML(
        "beforeend",
        `<alchemy-list-filter items-selector=".item" hotkey="alt+f">
          <input type="text">
          <button type="button">Clear</button>
        </alchemy-list-filter>`
      )
      return document.querySelector("alchemy-list-filter input")
    }

    beforeEach(() => {
      document.body.innerHTML = ""
      hotkeys()
    })

    afterEach(() => {
      document.body.innerHTML = ""
    })

    it("blurs the filter on esc if the list filter connected before the hotkeys got bound", () => {
      const filterField = renderListFilter()
      hotkeys()

      press(70, { altKey: true })
      expect(document.activeElement).toBe(filterField)
      press(27)

      expect(document.activeElement).not.toBe(filterField)
    })

    it("blurs the filter on esc if the list filter connected after the hotkeys got bound", () => {
      hotkeys()
      const filterField = renderListFilter()

      press(70, { altKey: true })
      expect(document.activeElement).toBe(filterField)
      press(27)

      expect(document.activeElement).not.toBe(filterField)
    })
  })
})
