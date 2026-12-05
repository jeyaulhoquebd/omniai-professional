/// Entry point for the Omni Professional visionOS app.
//

// Import the SwiftUI framework, which provides the infrastructure for building visionOS user interfaces.
import SwiftUI

// The @main attribute marks this struct as the application's entry point.
@main
// Defines the main application structure conforming to the App protocol.
struct Omni_Professional_visionOSApp: App {
    // The body property defines the content and behavior of the app.
    var body: some Scene {
        // Creates a new window group, which manages one or more instances of your app’s UI.
        WindowGroup {
            // Sets the initial content view for the app window.
            OmniAIDemoView()
        }
    }
}
