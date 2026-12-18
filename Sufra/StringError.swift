import Foundation

/// Stopgap, and it should go: `DailyCloseEngine.plan` returns `Result<Plan, String>`, and `Result`
/// only carries a type that conforms to `Error`. This lets the refusal sentence be the failure
/// without rewriting م٣'s engine on the release branch. When م٣ wraps the sentence in its own error
/// type, delete this file.
extension String: Error {}
