// AdmobAds.swift
// Provides Banner, Interstitial, and Rewarded Ad functionality using Google Mobile Ads SDK. Also manages a credit system for rewarded ads.

import Foundation
import StoreKit
import SwiftUI
import Combine
import GoogleMobileAds


// ===== BannerViewContainer =====

/// SwiftUI wrapper for displaying a Google Mobile Ads banner.
struct BannerViewContainer: UIViewRepresentable {
    typealias UIViewType = BannerView
    
    /// Stores the desired ad size.
    let adSize: AdSize
    
    /// Stores the desired ad size.
    init(_ adSize: AdSize) {
        self.adSize = adSize
    }
    
    /// Creates and returns a configured BannerView with ad unit ID and loads an ad.
    func makeUIView(context: Context) -> BannerView {
        let banner = BannerView(adSize: adSize)
        banner.adUnitID = "ca-app-pub-3940256099942544/2435281174"
        banner.load(Request())
        return banner
    }
    
    /// Required by UIViewRepresentable but unused here.
    func updateUIView(_ uiView: BannerView, context: Context) {}
}

// ===== InterstitialViewModel =====

/// ViewModel to manage lifecycle and presentation of interstitial ads.
class InterstitialViewModel: NSObject, FullScreenContentDelegate {
    private var interstitialAd: InterstitialAd?
    
    /// Initializes and starts loading an interstitial ad immediately.
    override init() {
        super.init()
        Task {
            await loadAd()
        }
    }
    
    /// Loads a new interstitial ad asynchronously.
    func loadAd() async {
        do {
            interstitialAd = try await InterstitialAd.load(
                with: "ca-app-pub-3940256099942544/4411468910", request: Request())
            interstitialAd?.fullScreenContentDelegate = self
        } catch {
            print("Failed to load interstitial ad with error: \(error.localizedDescription)")
        }
    }
    
    #if canImport(UIKit)
    /// Presents the ad if loaded, then reloads for next time.
    func showAd(from viewController: UIViewController) {
        guard let ad = interstitialAd else { return }
        ad.present(from: viewController)
        interstitialAd = nil
        // Reload next ad after a short delay to allow ad to be shown and dismissed
        Task {
            await loadAd()
        }
    }
    #endif
    
    /// Reloads an ad after dismissal.
    func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
        Task {
            await loadAd()
        }
    }
}

// ===== RewardedViewModel =====

/// ViewModel for rewarded ads and managing a credits system. Handles ad loading, presenting, and daily credit refills.
class RewardedViewModel: NSObject, ObservableObject, FullScreenContentDelegate {
    /// Current available credits for watching or spending on ads.
    @Published private(set) var credits: Int = 0
    internal var rewardedAd: RewardedAd?
    private let creditsKey = "rewarded_credits"
    private let lastRefillKey = "rewarded_last_refill"
    private let maxCredits = 100
    private let dailyRefillAmount = 10
    private let rewardAmount = 5
    private let userDefaults = UserDefaults.standard
    
    /// Initializes credits from UserDefaults and refills if it's a new day or no credits exist.
    override init() {
        super.init()
        self.credits = userDefaults.integer(forKey: creditsKey)
        // If no value, initialize to max credits
        if userDefaults.object(forKey: creditsKey) == nil {
            credits = maxCredits
            userDefaults.set(credits, forKey: creditsKey)
        }
        checkAndRefillCreditsIfNeeded()
    }
    
    /// Loads a new rewarded ad asynchronously.
    func loadAd() async {
        do {
            rewardedAd = try await RewardedAd.load(
                with: "ca-app-pub-3940256099942544/1712485313", request: Request())
            rewardedAd?.fullScreenContentDelegate = self
        } catch {
            print("Failed to load rewarded ad with error: \(error.localizedDescription)")
        }
    }
    
    /// Attempts to spend one credit. Returns true if successful.
    func spendCredit() -> Bool {
        checkAndRefillCreditsIfNeeded()
        guard credits > 0 else { return false }
        credits -= 1
        userDefaults.set(credits, forKey: creditsKey)
        return true
    }
    
    /// Adds reward credits, up to the max allowed.
    func grantRewardCredits() {
        checkAndRefillCreditsIfNeeded()
        credits = min(credits + rewardAmount, maxCredits)
        userDefaults.set(credits, forKey: creditsKey)
    }
    
    /// Adds a specified number of credits, clamped to maxCredits.
    func addCoins(_ amount: Int) {
        DispatchQueue.main.async {
            self.credits = min(self.credits + amount, self.maxCredits)
            self.userDefaults.set(self.credits, forKey: self.creditsKey)
        }
    }
    
    /// Presents the rewarded ad and grants credits if completed.
    func showAd() {
        guard let rewardedAd = rewardedAd else {
            print("Ad wasn't ready.")
            return
        }
        rewardedAd.present(from: nil) {
            print("Ad completed, granting reward.")
            self.addCoins(self.rewardAmount)
            Task { await self.loadAd() }
        }
    }
    
    /// Checks if a new day has started or credits are depleted, then refills credits accordingly.
    func checkAndRefillCreditsIfNeeded() {
        let now = Date()
        let calendar = Calendar.current
        let lastRefill = userDefaults.object(forKey: lastRefillKey) as? Date ?? .distantPast
        // Only refill if a new day has started, or credits are zero and never refilled.
        if credits == 0 || !calendar.isDate(lastRefill, inSameDayAs: now) {
            // Reset to daily refill amount to allow daily usage of ads
            credits = dailyRefillAmount
            userDefaults.set(credits, forKey: creditsKey)
            userDefaults.set(now, forKey: lastRefillKey)
        }
    }
    

}
