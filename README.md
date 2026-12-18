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

- **CAPTCHA is off, by decision.** The Supabase project has one project-wide
  CAPTCHA toggle and it is off, so password sign-in sends no Turnstile token and
  the sign-in screen is fully native: there is no web view in the path at all.
  `Config.captchaRequired` is `false` and a test pins it, because turning it on
  is a decision and not a fix. The Turnstile path still exists for the day that
  decision changes: turn the toggle on in Supabase, set `Config.captchaRequired`
  to `true`, and the small web view in `CaptchaView.swift` loads with the web
  app's origin, which is the origin the sitekey is registered for.
- **Signing.** The ipa is intentionally unsigned. CI never touches an Apple
  certificate.
- **Where the data model comes from.** `index.html` / `app-sync.js` in the web
  repo are the reference: `auth/v1/token` → `members` → `battalion_data.data`.

## Build

CI: `.github/workflows/ios.yml` runs on `macos-15`, generates the Xcode project
with XcodeGen, builds for `iphoneos` with code signing off, packages
`Payload/Sufra.app` into `Sufra-unsigned.ipa`, then runs the UI test in the
simulator and exports screenshots.
