import key from "keymaster"

const bindedHotkeys = []

export default function (scope = document) {
  // Unbind all previously registered hotkeys if we are not inside a dialog.
  if (scope === document) {
    // Without a scope keymaster only unbinds the keys of the currently active scope.
    bindedHotkeys.forEach(([hotkey, keyScope]) => key.unbind(hotkey, keyScope))
    bindedHotkeys.length = 0
  }

  // Binds keyboard shortcuts to search fields.
  const search_fields = scope.querySelectorAll(".search_input_field")
  const search_fields_clear = scope.querySelectorAll(
    ".search_field_clear, .js_filter_field_clear"
  )
  // Without search fields it would only switch the scope away from a list
  // filter that is bound to alt+f as well, which then ignores esc.
  if (search_fields.length) {
    key("alt+f", function () {
      key.setScope("search")
      search_fields.forEach((el) => el.focus({ focusVisible: true }))
      return false
    })
    bindedHotkeys.push(["alt+f", "all"])
  }
  key("esc", "search", function () {
    search_fields_clear.forEach((el) => el.click())
    search_fields.forEach((el) => el.blur())
  })
  bindedHotkeys.push(["esc", "search"])

  bindHotkeyButtons(scope)
}

// Binds click events to buttons with hotkeys.
//
// Simply add a data-alchemy-hotkey attribute to your link.
// If a hotkey is triggered by user, the click event of the element gets triggerd.
//
function bindHotkeyButtons(scope) {
  scope.querySelectorAll("[data-alchemy-hotkey]").forEach(function (el) {
    const hotkey = el.dataset.alchemyHotkey
    key(hotkey, () => {
      // A reloaded turbo frame leaves the binding of its replaced button behind.
      if (el.isConnected) el.click()
    })
    bindedHotkeys.push([hotkey, "all"])
  })
}

// Turbo frames with a src load after turbo:load already bound the hotkeys of the page.
document.addEventListener("turbo:frame-load", (event) => {
  bindHotkeyButtons(event.target)
})
