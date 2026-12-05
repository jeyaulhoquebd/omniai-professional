//
//  InApp.swift
//


// MARK: - In-App Purchases UI and Logic
// This SwiftUI view provides the interface for purchasing and restoring in-app purchases using StoreKit.

import SwiftUI
import StoreKit

struct InApp: View {
    /// Store object that manages fetching products, purchases, and errors.
    @StateObject var store = AppStore()
    /// Controls the presentation of error alerts (not currently used, but can be extended).
    @State private var showError = false
    /// Used to adapt button foreground/background colors for light/dark mode.
    @Environment(\.colorScheme) var colorScheme
    
    /// The main UI layout for displaying premium features, products, and purchase/restore actions.
    var body: some View {
        ScrollView{
            VStack(spacing: 32) {
                // Header describing the premium offering
                VStack(spacing: 8) {
                    Text("Omni AI")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.primary)
                    Text("Premium features and access to exclusive content.")
                        .multilineTextAlignment(.center)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
              
                // Show a loading indicator while products are being fetched, or render the paywall rows
                if store.products.isEmpty {
                    ProgressView()
                        .padding(.vertical, 40)
                } else {
                    VStack(spacing: 16) {
                        ForEach(store.products, id: \.id) { product in
                            paywallRow(for: product)
                        }
                    }
                }
                
                // Button to restore previous purchases (calls AppStore logic)
                Button(action: { Task { await store.updatePurchasedProducts() } }) {
                    Text("Restore Purchases")
                        .font(.body.weight(.regular))
                        .foregroundStyle(.gray)
                }
                .buttonStyle(.borderless)
                .padding(.bottom, 12)
            }
            .padding(.top, 14)
            //.background(Color(.systemGroupedBackground).ignoresSafeArea())
            // Displays an alert for any error messages supplied by the store
            .alert(isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.clearError() } })) {
                Alert(title: Text("Error"), message: Text(store.errorMessage ?? ""), dismissButton: .default(Text("OK")))
            }
        }
    }
    
    /// Shows a single purchase option row for the given StoreKit product,
    /// handling owned states, purchase-in-progress, and rendering a buy button or 'Owned' badge.
    @ViewBuilder
    func paywallRow(for product: Product) -> some View {
        // State: is this product already purchased or being purchased?
        let isOwned = store.purchasedProductIDs.contains(product.id)
        let isPurchasing = store.purchaseInProgress == product.id

        HStack(spacing: 5){
            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(product.displayPrice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .padding(.leading,10)
            Spacer()
            // Show a progress spinner while purchasing
            if isPurchasing {
                ProgressView()
            // Show 'Owned' badge for purchased products
            } else if isOwned {
                Text("Owned")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.gray), in: Capsule())
            // Show buy button for products not yet owned
            } else {
                Button(action: { Task { await store.purchase(product) } }) {
                    Text("Buy")
                        .padding()
                        .foregroundStyle(colorScheme == .dark  ? .black : .white)
                        .font(.body.bold())
                }
                .background(colorScheme == .dark  ? .white : .black)
                .cornerRadius(99)
                .disabled(store.purchaseInProgress != nil)
                .padding(.trailing,10)
            }
        }
        // Row card background with rounded corners, subtle border, and shadow
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(.gray.opacity(0.14))
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .stroke(Color.gray.opacity(0.16), lineWidth: 1)
                )
                .shadow(color: Color(.black).opacity(0.06), radius: 4, x: 0, y: 2)
        )
    }
}

// SwiftUI preview for development
#Preview {
    InApp()
}
