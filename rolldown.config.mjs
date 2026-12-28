import { defineConfig } from "rolldown"

export default defineConfig([
  {
    input: "node_modules/clipboard/dist/clipboard.min.js",
    output: {
      file: "vendor/javascript/clipboard.min.js",
      minify: true
    },
    context: "window"
  },
  {
    input: "node_modules/cropperjs/dist/cropper.esm.js",
    output: {
      file: "vendor/javascript/cropperjs.min.js",
      minify: true
    },
    context: "window"
  },
  {
    input: "node_modules/flatpickr/dist/esm/index.js",
    output: {
      file: "vendor/javascript/flatpickr.min.js",
      minify: true
    },
    context: "window"
  },
  {
    input: "node_modules/keymaster/keymaster.js",
    output: {
      file: "vendor/javascript/keymaster.min.js",
      minify: true
    },
    context: "window"
  },
  {
    input: "node_modules/sortablejs/modular/sortable.esm.js",
    output: {
      file: "vendor/javascript/sortable.min.js",
      minify: true
    }
  },
  {
    input: "node_modules/@ungap/custom-elements/min.js",
    output: {
      file: "vendor/javascript/ungap-custom-elements.min.js",
      minify: true
    }
  },
  {
    input: "node_modules/@floating-ui/dom/dist/floating-ui.dom.esm.js",
    output: {
      file: "vendor/javascript/floating-ui.min.js",
      minify: true
    }
  },
  {
    input: "bundles/shoelace.js",
    output: {
      file: "vendor/javascript/shoelace.min.js",
      minify: true
    },
    external: ["@floating-ui/dom"]
  },
  {
    input: "bundles/tinymce.js",
    output: {
      file: "vendor/javascript/tinymce.min.js",
      name: "tinymce",
      format: "esm",
      minify: true
    },
    resolve: {
      modules: ["node_modules", "app/javascript"]
    }
  },
  {
    input: "bundles/tom-select.js",
    output: {
      file: "vendor/javascript/tom-select.min.js",
      minify: true
    }
  },
  {
    input: "app/javascript/preview.js",
    output: {
      file: "app/assets/builds/alchemy/preview.min.js",
      format: "iife",
      minify: true
    },
    context: "window"
  }
])
