# Security Policy

## Supported Versions

Only the latest minor release receives security fixes. Older releases are not patched, so please upgrade to the latest version to receive them.

## Reporting a Vulnerability

Please report vulnerabilities privately through [GitHub Security Advisories](https://github.com/AlchemyCMS/alchemy_cms/security/advisories/new). Do not open a public issue or pull request.

Before you submit a report, check that it is not already known. Search the [published advisories](https://github.com/AlchemyCMS/alchemy_cms/security/advisories) and the [issues](https://github.com/AlchemyCMS/alchemy_cms/issues), and test against the latest release or the `main` branch, because the problem may already be fixed. We close duplicates and credit the first reporter of an issue.

If you cannot use GitHub, send a preferably encrypted email to alchemy@blish.cloud

PGP public key finger print

52D3 2070 4BF3 E5C5 035C  BC71 17E9 E620 A96B 4CE0

## Threat Model

Please read this before you report. We close reports that rely on the following behavior as working as intended.

### Admin users are trusted

Authors, editors and admins are trusted staff. Nobody can sign up for these roles. Only the very first admin is created through the signup form, and every other account is created by an admin. An attack that requires one of these roles needs high privileges, so please score it with `PR:H`. Only the member role can be self-registered, when the host application offers a public signup.

### Editors can publish HTML

Authors and editors are allowed to publish markup to the website. The `Html` ingredient renders its value unescaped by design. That a user with one of these roles can put a `<script>` tag on a page is not a vulnerability.

### Sites and languages are not tenants

Sites and languages are not authorization boundaries. Permissions depend only on the user's role (and the `editable_by` setting of a page layout), never on a site or language. A user can manage the content of every site and every language that their role permits. Switching the current site or language in the admin is a view preference, not an access grant. Reports about crossing from one site or language into another are not vulnerabilities.

Sites and languages do scope what public visitors see. Content of one site or of an unpublished language showing up on another site's frontend is a vulnerability, and we want to hear about it.

### Restricted pages protect their content, not their existence

A restricted page can only be read by logged-in members, but its name and URL are not secret. The default menus link to published restricted pages for every visitor, so that members can find them and log in. Reports that only reveal the name or URL of a published restricted page are not vulnerabilities. Reading the content of a restricted page without permission, or seeing anything of an unpublished page, is.

### Attachments and pictures are not access controlled

Files and pictures in the library are served to anyone who knows their URL. Alchemy hides an attachment from guests while it is only attached to restricted pages, but this is a convenience, not a protection. It does not apply to files that are only linked from text, to direct storage or CDN URLs (as used with remote storage like S3), or to responses that a cache in front of your application has stored. Pictures are never restricted. Do not upload confidential files. If you need to protect files, serve them from your own application with your own authorization. Reports about downloading attachments or pictures without permission are not vulnerabilities.

## Securing Your Installation

Alchemy is a Rails engine that runs inside your application, so the owner of the site is responsible for configuring it securely. Reports that only apply to an installation that skipped one of the following are not vulnerabilities in Alchemy.

### Sanitize Richtext

In Alchemy 8.4 a Richtext ingredient renders its value unescaped, unless it has a [`sanitizer:` setting](https://guides.alchemy-cms.com/how_to_customize_tinymce.html#html-sanitization). Configure one on every Richtext ingredient and allow only the tags and attributes the element needs. From Alchemy 9.0 on, Richtext is sanitized by default to the markup its TinyMCE toolbar can produce. If you add custom TinyMCE buttons, subclass `Alchemy::RichtextSanitizer` and set `Alchemy.config.richtext_sanitizer` instead of turning sanitizing off.

### Enable the admin Content Security Policy

Alchemy can send a Content Security Policy with its admin responses, which limits the damage a script injected by an editor can do to other admin users. In Alchemy 8.4 it is opt-in:

```ruby
Alchemy.config.admin_content_security_policy = "Alchemy::Admin::ContentSecurityPolicy"
```

From Alchemy 9.0 on it is enabled by default. Alchemy never replaces a policy your application has configured itself.

### Add a Content Security Policy to your frontend

Alchemy does not send a Content Security Policy with your public pages. Editor supplied content, like links of menu nodes and link ingredients, is rendered there, so configure a policy with Rails' [`content_security_policy`](https://guides.rubyonrails.org/security.html#content-security-policy-header) in your application.
