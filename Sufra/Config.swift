import Foundation

/// Values come from the web app (app-sync.js) so both clients talk to the same
/// Supabase project. The anon key is the public client key, same one the web app ships.
enum Config {
    static let supabaseURL = URL(string: "https://rooooavlrrlveuznoxul.supabase.co")!
    static let anonKey = "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InJvb29vYXZscnJsdmV1em5veHVsIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTM0Mzg3NjIsImV4cCI6MjEwOTAxNDc2Mn0.-5Bs8gOGcnAZXYHCzl7THEjUs28GKreBWkMuXTjORWI"
    static let turnstileSiteKey = "0x4AAAAAAGto3E2owLjbp49J"
    /// Page origin the Turnstile widget must be rendered from: the web app's own
    /// origin is on the sitekey's allowlist. See CaptchaView.
    static let captchaOrigin = URL(string: "https://sufra-mis.pages.dev/")!
    /// CAPTCHA protection is off on the project (Supabase has one project-wide
    /// toggle, it cannot be scoped to sign-up only). Sign-in is fully native.
    static let captchaRequired = false
    /// Wrong-password lockout, done in the app because Supabase has no per-account
    /// lockout setting.
    static let maxFailedAttempts = 5
    static let lockoutMinutes = 15
}
