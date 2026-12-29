import "@ungap/custom-elements"
import { Turbo } from "@hotwired/turbo-rails"

import Initializer from "alchemy_admin/initializer"
import { openConfirmDialog } from "alchemy_admin/confirm_dialog"
import "alchemy_admin/tinymce/alchemy_link_plugin"

import "alchemy_admin/turbo_stream_actions"

// Web Components
import "alchemy_admin/components"

// Shoelace Setup
import "alchemy_admin/shoelace_theme"

Turbo.config.forms.confirm = openConfirmDialog
document.addEventListener("turbo:load", Initializer)

// Public API for extensions
export { RemoteSelect } from "alchemy_admin/components/remote_select"
export { PageSelect } from "alchemy_admin/components/page_select"
export { AttachmentSelect } from "alchemy_admin/components/attachment_select"
export { ElementSelect } from "alchemy_admin/components/element_select"
export { TagsAutocomplete } from "alchemy_admin/components/tags_autocomplete"
export { Tinymce } from "alchemy_admin/components/tinymce"
export { on } from "alchemy_admin/utils/events"
export { translate } from "alchemy_admin/i18n"
export { currentDialog, closeCurrentDialog } from "alchemy_admin/dialog"
export * as FixedElements from "alchemy_admin/fixed_elements"
export { growl } from "alchemy_admin/growler"
export { LinkDialog } from "alchemy_admin/link_dialog"
export { default as pleaseWaitOverlay } from "alchemy_admin/please_wait_overlay"
export { default as Spinner } from "alchemy_admin/spinner"
export { reloadPreview } from "alchemy_admin/components/preview_window"
