// The import map serves these bundles to the browser, while vitest resolves the
// packages from node_modules. Importing the bundles would not help either, since
// vitest adds a missing default export on its own. So we look at the source.
import keymaster from "vendor/keymaster.min.js?raw"
import clipboard from "vendor/clipboard.min.js?raw"
import tinymce from "vendor/tinymce.min.js?raw"

const DEFAULT_EXPORT = /export\s*(default\b|\{[^}]*\bas default\b)/

describe("vendor bundles", () => {
  it.each([
    ["keymaster", keymaster],
    ["clipboard", clipboard],
    ["tinymce", tinymce]
  ])("%s has a default export", (_name, source) => {
    expect(source).toMatch(DEFAULT_EXPORT)
  })
})
