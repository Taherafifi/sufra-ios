# sufra-ios

Native iOS app for Sufra (Swift + SwiftUI), built in CI on a macOS runner and
delivered as an unsigned `.ipa` that is signed on a Windows laptop with a free
Apple ID (Sideloadly).

This is a separate project from the web app. It talks to the same Supabase
project, so both see the same data.

## Milestone 1

- Sign in with the existing Sufra email + password.
- Inventory screen reading the real battalion document from Supabase, using the
  same stock formula as the web app (opening stock + purchases − usage from
  logged meals and waste + manual counts, valued oldest-lot-first).

## Notes

- **CAPTCHA.** The Supabase project has CAPTCHA protection on for password
  sign-in, so the app has to send a Cloudflare Turnstile token. Turnstile has no
  native SDK: it runs in a small web view (`CaptchaView.swift`) loaded with the
  web app's origin, which is the origin the sitekey is registered for. If that
  toggle is ever turned off in Supabase, set `Config.captchaRequired = false`
  and the sign-in screen becomes fully native with no web view at all.
- **Signing.** The ipa is intentionally unsigned. CI never touches an Apple
  certificate.
- **Where the data model comes from.** `index.html` / `app-sync.js` in the web
  repo are the reference: `auth/v1/token` → `members` → `battalion_data.data`.

## Build

CI: `.github/workflows/ios.yml` runs on `macos-15`, generates the Xcode project
with XcodeGen, builds for `iphoneos` with code signing off, packages
`Payload/Sufra.app` into `Sufra-unsigned.ipa`, then runs the UI test in the
simulator and exports screenshots.
