//  This file defines the in-app purchase paywall UI,
//  allowing users to view, buy, and restore premium products.
//

import SwiftUI
import StoreKit

// This view represents the paywall and purchase UI.
struct InApp: View {
    // Manages the StoreKit logic, product lists, and purchases.
    @StateObject var store = AppStore()
    // Tracks showing error alerts (though not directly used here, kept for clarity).
    @State private var showError = false
    // Used to adapt button colors for dark/light modes.
    @Environment(\.colorScheme) var colorScheme
    @Environment(\.dismiss) private var dismiss
    
    // The main layout of the paywall: header, product list, and restore purchases button.
    var body: some View {
        ScrollView{
            VStack(spacing: 32) {
                
                HStack{
                    
                    Spacer()
                    
                    Button(action: { dismiss() }) {
                        Image(systemName: "xmark")
                            .font(.title3.weight(.semibold))
                            .foregroundStyle(.gray)
                            .padding(8)
                    }
                    .buttonStyle(.borderless)
                    
                }
                .padding(.top,-25)
                
                VStack(spacing: 8) {
                    Text("Omni AI")
                        .font(.largeTitle.bold())
                        .foregroundStyle(.primary)
                    Text("Premium features and access to exclusive content.")
                        .multilineTextAlignment(.center)
                        .font(.body)
                        .foregroundStyle(.secondary)
                }
                .padding(.top,-25)
                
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
                
                Button(action: { Task { await store.updatePurchasedProducts() } }) {
                    Text("Restore Purchases")
                        .font(.body.weight(.regular))
                        .foregroundStyle(.gray)
                }
                .buttonStyle(.borderless)
                .padding(.bottom, 12)
            }
            .padding(.horizontal, 28)
            .padding(.top, 44)
            //.background(Color(.systemGroupedBackground).ignoresSafeArea())
            // Displays any errors from purchases or product loading.
            .alert(isPresented: Binding(get: { store.errorMessage != nil }, set: { if !$0 { store.clearError() } })) {
                Alert(title: Text("Error"), message: Text(store.errorMessage ?? ""), dismissButton: .default(Text("OK")))
            }
        }
    }
    
    // Helper that generates a row for each available product,
    // showing its state (buy, owned, or loading).
    @ViewBuilder
    func paywallRow(for product: Product) -> some View {
        let isOwned = store.purchasedProductIDs.contains(product.id)
        let isPurchasing = store.purchaseInProgress == product.id

        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(product.displayName)
                    .font(.headline)
                    .foregroundStyle(.primary)
                Text(product.displayPrice)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if isPurchasing {
                // Show a progress indicator while purchasing.
                ProgressView()
            } else if isOwned {
                // Indicate the product is already owned.
                Text("Owned")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(Color(.gray), in: Capsule())
            } else {
                // Show buy button for products not yet purchased.
                Button(action: { Task { await store.purchase(product) } }) {
                    Text("Buy")
                        .padding()
                        .foregroundStyle(colorScheme == .dark  ? .black : .white)
                        .font(.body.bold())
                }
                .background(colorScheme == .dark  ? .white : .black)
                .cornerRadius(20)
                .disabled(store.purchaseInProgress != nil)
            }
        }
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

// SwiftUI preview
#Preview {
    InApp()
}
