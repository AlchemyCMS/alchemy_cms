import { vi } from "vitest"
import hotkeys from "alchemy_admin/hotkeys"

// Use the real library instead of the mock from the setup file.
vi.unmock("keymaster")

function press(keyCode, modifiers = {}) {
  const event = new KeyboardEvent("keydown", { bubbles: true, ...modifiers })
  Object.defineProperty(event, "keyCode", { value: keyCode })
  document.body.dispatchEvent(event)
}

describe("hotkeys", () => {
  it("clicks elements with a data-alchemy-hotkey", () => {
    document.body.innerHTML = `<button data-alchemy-hotkey="alt+n"></button>`
    const onClick = vi.fn()
    document.querySelector("button").addEventListener("click", onClick)

    hotkeys()
    press(78, { altKey: true })

    expect(onClick).toHaveBeenCalledTimes(1)
  })
})
