// Omni_Professional_macOSApp.swift
// Main entry point for the Omni Professional macOS App.
// Sets up the application and initial window content using SwiftUI.

import SwiftUI

// The @main attribute designates the entry point for the SwiftUI macOS application.
@main
// The main App struct conforming to the SwiftUI App protocol.
struct Omni_Professional_macOSApp: App {
    // The scene hierarchy of the app. Defines the main window group.
    var body: some Scene {
        // Creates the main window and sets its root view to OmniAIDemoView.
        WindowGroup {
            OmniAIDemoView()
                .frame(minWidth: 800,minHeight: 600)
        }
        .defaultSize(width: 900, height: 700)
        .windowResizability(.contentMinSize)
    }
}
