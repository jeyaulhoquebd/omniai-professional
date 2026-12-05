import Foundation
import StoreKit
import SwiftUI
import Combine

// AppStore is an ObservableObject that manages StoreKit product loading, purchases,
// and entitlement updates for in-app purchases or subscriptions. Handles async product
// requests, tracks purchases, and manages error messages for UI feedback.

@Observable
@MainActor
class AppStore: ObservableObject {
    // Product IDs for each available purchase option
    // Weekly, Monthly, Yearly subscriptions and Lifetime purchase
    static let weeklyID = "Omni.Weekly"
    static let monthlyID = "Omni.Monthly"
    static let yearlyID = "Omni.Annual"
    static let lifetimeID = "Omni.Lifetime"
    
    // The loaded Product objects from StoreKit
    var products: [Product] = []
    // Set of product IDs the user currently owns
    var purchasedProductIDs: Set<String> = []
    // The product ID currently being purchased (if any)
    var purchaseInProgress: String? = nil
    // Message for errors to display in the UI
    var errorMessage: String? = nil
    
    // Computed property for all product IDs, filtering any empty ones
    var productIDs: [String] {
        [Self.weeklyID, Self.monthlyID, Self.yearlyID, Self.lifetimeID].filter { !$0.isEmpty }
    }
    
    // On initialization, asynchronously load products and update entitlements
    init() {
        Task {
            await self.loadProducts()
            await self.updatePurchasedProducts()
        }
    }
    
    // Loads the available StoreKit products for the app's product IDs.
    // Orders products to match the productIDs property.
    // Updates 'products' and sets 'errorMessage' if any IDs are missing.
    func loadProducts() async {
        let requestedIDs = productIDs
        print("[AppStore] Requesting products: \(requestedIDs)")
        do {
            let products = try await Product.products(for: requestedIDs)
            let loadedIDs = products.map { $0.id }
            print("[AppStore] Loaded products: \(loadedIDs)")
            // Order products per productIDs array order
            // Map loaded products to requested IDs order
            let orderedProducts = requestedIDs.compactMap { id in
                products.first(where: { $0.id == id })
            }
            // Identify any missing product IDs that were not loaded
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
            // Handle failure to load products
            await MainActor.run {
                self.errorMessage = "Failed to load products: \(error.localizedDescription)"
            }
            print("[AppStore] ERROR: Failed to load products: \(error)")
        }
    }
    
    // Iterates through StoreKit current entitlements to update which products have been purchased.
    // Only verified transactions are considered valid purchases.
    func updatePurchasedProducts() async {
        var purchasedIDs: Set<String> = []
        // Iterate over current entitlements asynchronously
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
    
    // Initiates a purchase for the given product.
    // Handles StoreKit's purchase results and updates purchased products or error messages.
    func purchase(_ product: Product) async {
        purchaseInProgress = product.id
        defer { purchaseInProgress = nil }
        do {
            let result = try await product.purchase()
            // Handle different purchase results from StoreKit
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(_):
                    await updatePurchasedProducts()
                case .unverified(_, let error):
                    errorMessage = "Purchase unverified: \(error.localizedDescription)"
                }
            case .userCancelled:
                break
            case .pending:
                errorMessage = "Purchase pending. Please check your payment method."
            @unknown default:
                errorMessage = "Unknown purchase result."
            }
        } catch {
            errorMessage = "Purchase failed: \(error.localizedDescription)"
        }
    }
    
    // Clears any error message (for UI to dismiss error alerts)
    func clearError() {
        errorMessage = nil
    }
}

