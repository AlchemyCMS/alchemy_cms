import { defineConfig } from "rolldown"

export default defineConfig({
  input: "app/javascript/alchemy_admin.js",
  output: {
    file: "app/assets/builds/alchemy/alchemy_admin.min.js",
    format: "es",
    sourcemap: true,
    minify: true
  },
  external: [
    "@ungap/custom-elements",
    "@hotwired/turbo-rails",
    "clipboard",
    "cropperjs",
    "flatpickr",
    "keymaster",
    "sortablejs",
    "shoelace",
    "tinymce",
    "tom-select",
    "@floating-ui/dom"
  ],
  resolve: {
    modules: ["node_modules", "app/javascript"]
  }
})
