import Foundation

/// What the Antigravity CLI adds beyond its quota (ADR 0022): nothing to set up and nothing to fix, but the integration
/// knows the tool, so an installed CLI that no entry names can be reported and the entry written.
public struct AntigravityIntegration: ProviderIntegration {
    public let id = "antigravity-cli"
    public let tool: AccountTool? = .antigravityCLI
    public let kinds: [ProblemKind] = []
    public let fixes: [FixDescriptor] = []

    public init() {}

    public func problems(for provider: ProviderConfig, in context: ProblemContext) -> [Problem] { [] }

    public func run(fix: String, for provider: ProviderConfig, in context: ProblemContext) -> FixResult {
        .failed("The Antigravity CLI has nothing to fix. Nothing was changed.")
    }
}
