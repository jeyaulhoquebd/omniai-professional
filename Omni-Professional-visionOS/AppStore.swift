//
//  AppStore.swift
//
//  This file manages App Store purchases and product loading for visionOS using StoreKit 2.
//

import Foundation
import StoreKit
import SwiftUI
import Combine

/// An observable object that manages in-app purchases, product retrieval, and purchase state.
@Observable
@MainActor
class AppStore: ObservableObject {
    /// The product identifier for the weekly subscription.
    static let weeklyID = "Omni.Weekly"
    /// The product identifier for the monthly subscription.
    static let monthlyID = "Omni.Monthly"
    /// The product identifier for the yearly subscription.
    static let yearlyID = "Omni.Annual"
    /// The product identifier for the lifetime purchase.
    static let lifetimeID = "Omni.Lifetime"

    /// The loaded StoreKit 2 products.
    var products: [Product] = []
    /// The set of purchased product identifiers.
    var purchasedProductIDs: Set<String> = []
    /// The product identifier currently in the purchase flow, if any.
    var purchaseInProgress: String? = nil
    /// The last error message encountered in purchase or loading.
    var errorMessage: String? = nil
    
    /// A list of all non-empty product IDs for StoreKit queries.
    var productIDs: [String] {
        [Self.weeklyID, Self.monthlyID, Self.yearlyID, Self.lifetimeID].filter { !$0.isEmpty }
    }
    
    /// Initializes the AppStore by loading products and updating purchased product states.
    init() {
        Task {
            await self.loadProducts()
            await self.updatePurchasedProducts()
        }
    }
    
    /// Asynchronously loads products from StoreKit, orders them according to productIDs,
    /// and surfaces any loading errors or missing products.
    func loadProducts() async {
        let requestedIDs = productIDs
        print("[AppStore] Requesting products: \(requestedIDs)")
        do {
            let products = try await Product.products(for: requestedIDs)
            let loadedIDs = products.map { $0.id }
            print("[AppStore] Loaded products: \(loadedIDs)")
            // Order products per productIDs array order
            let orderedProducts = requestedIDs.compactMap { id in
                products.first(where: { $0.id == id })
            }
            let missingIDs = requestedIDs.filter { id in !loadedIDs.contains(id) }
            await MainActor.run {
                self.products = orderedProducts
                if !missingIDs.isEmpty {
                    let msg = "Missing products for IDs: \(missingIDs.joined(separator: ", "))"
                    print("[AppStore] ERROR: \(msg)")
                    self.errorMessage = (self.errorMessage ?? "") + "\n" + msg
                }
            }
        } catch {
            await MainActor.run {
                self.errorMessage = "Failed to load products: \(error.localizedDescription)"
            }
            print("[AppStore] ERROR: Failed to load products: \(error)")
        }
    }
    
    /// Checks the current entitlements and updates the in-memory set of purchased products.
    func updatePurchasedProducts() async {
        var purchasedIDs: Set<String> = []
        for await result in Transaction.currentEntitlements {
            switch result {
            case .verified(let transaction):
                purchasedIDs.insert(transaction.productID)
            case .unverified:
                break // Ignore unverified transactions
            }
        }
        DispatchQueue.main.async {
            self.purchasedProductIDs = purchasedIDs
        }
    }
    
    /// StoreKit 2 purchase flow for all supported Apple platforms, including visionOS.
    /// Note: The actual purchase logic here may be incomplete or placeholder.
    func purchase(_ product: Product) async {
        
        @Environment(\.purchase) var purchase
        Task {
            let purchaseResult: Product.PurchaseResult
            purchaseResult = try await purchase(product)
        }
        
    }
    
    /// Resets the error state for the view.
    func clearError() {
        errorMessage = nil
    }
}

