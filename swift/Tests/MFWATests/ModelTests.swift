// Tests require Xcode (XCTest/Testing framework) which is not available with CLT-only.
// Build verification is done via `swift build`.
// These tests are structured for when Xcode is available.
//
// To run: install Xcode, then `swift test`
//
// Test inventory:
// - FirewallRule: displayAction, displayDirection
// - ALFAppRule: appName extraction from path
// - CommandResult: succeeded, isAccessDenied
// - TrafficStats: zero constant
// - RiskLevel: all cases
// - OutcomeCategory: all 12 cases
// - SidebarItem: category mapping
// - SidebarCategory: items non-empty
// - ServiceCategory: all 5 cases
// - OptionDefault: bool/string/int values
// - DefaultPolicy: open/ask/restricted
