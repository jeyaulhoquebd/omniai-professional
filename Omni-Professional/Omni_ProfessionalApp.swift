//
//  Omni_ProfessionalApp.swift
//
// This file is the main entry point of the Omni Professional app, initializing and launching the SwiftUI application.

// Importing necessary frameworks for UI and Google Mobile Ads functionality
import SwiftUI
import GoogleMobileAds

// The application delegate for the SwiftUI app, responsible for app lifecycle and configuration
@main
struct Omni_ProfessionalApp: App {
    
    init(){
        // Initialize the Google Mobile Ads SDK at app launch
        MobileAds.shared.start()
    }
    
    // The body property defines the scene(s) for the SwiftUI App, here returning a WindowGroup scene
    var body: some Scene {
        
        WindowGroup {
            // Root view of the app, set to OmniAIDemoView()
            OmniAIDemoView()
        }
    }
}
