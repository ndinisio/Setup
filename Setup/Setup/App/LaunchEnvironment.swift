//
//  LaunchEnvironment.swift
//  setup
//
//  Launch arguments that make automated runs deterministic.
//
//  Without these a UI test starts against whatever the simulator happened to be
//  left holding — onboarding may or may not appear, the inventory may or may not
//  be empty — and a test that flaky is worse than no test. Nothing here is
//  reachable in ordinary use: the arguments are set by the test target.
//

import Foundation

enum LaunchEnvironment {

    private static var arguments: [String] {
        ProcessInfo.processInfo.arguments
    }

    /// Runs against an in-memory store and skips onboarding, so every run starts
    /// from the same place and leaves nothing behind.
    static var isUITesting: Bool {
        arguments.contains("-uiTesting")
    }

    /// Populates the example setup at launch, for tests that need something to
    /// look at rather than an empty state.
    static var seedsSampleSetup: Bool {
        arguments.contains("-seedSampleSetup")
    }
}
