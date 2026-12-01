import Foundation
import StoreKit
import Combine

// MARK: - Tip Distribution Mode

enum TipJarDistributionMode: String, CaseIterable, Identifiable {
    case appStoreIAP = "App Store Mode (StoreKit 2 In-App Purchases)"
    case directExternal = "Direct Build Mode (Venmo & Cash App Links)"
    case hybridBoth = "Show Both (Local Testing)"

    var id: String { rawValue }

    /// Default mode based on compile-time flag `APP_STORE_BUILD`
    static var defaultMode: TipJarDistributionMode {
        #if APP_STORE_BUILD
        return .appStoreIAP
        #else
        return .hybridBoth
        #endif
    }

    var showsStoreKitTips: Bool {
        self == .appStoreIAP || self == .hybridBoth
    }

    var showsExternalVenmoCashApp: Bool {
        #if APP_STORE_BUILD
        return false
        #else
        return self == .directExternal || self == .hybridBoth
        #endif
    }
}

// MARK: - StoreKit 2 Consumable Tip Product Metadata

struct TipTierDescriptor: Identifiable {
    let id: String // App Store Connect Product ID
    let emoji: String
    let title: String
    let fallbackPrice: String

    static let allTiers: [TipTierDescriptor] = [
        TipTierDescriptor(
            id: "com.soundengineer.FrequencyTrainer.tip.coffee",
            emoji: "☕️",
            title: "Studio Coffee Tip",
            fallbackPrice: "$1.99"
        ),
        TipTierDescriptor(
            id: "com.soundengineer.FrequencyTrainer.tip.studio",
            emoji: "🎚️",
            title: "XLR Cable Tip",
            fallbackPrice: "$4.99"
        ),
        TipTierDescriptor(
            id: "com.soundengineer.FrequencyTrainer.tip.mastering",
            emoji: "🏆",
            title: "Golden Ears Tip",
            fallbackPrice: "$9.99"
        )
    ]
}

// MARK: - TipJarManager (StoreKit 2)

@MainActor
final class TipJarManager: ObservableObject {
    @Published private(set) var products: [Product] = []
    @Published private(set) var isLoadingProducts: Bool = false
    @Published private(set) var purchaseInProgressID: String? = nil
    @Published var thankYouMessage: String? = nil
    @Published var errorMessage: String? = nil
    @Published var distributionMode: TipJarDistributionMode = TipJarDistributionMode.defaultMode

    private var updatesTask: Task<Void, Never>?

    init() {
        updatesTask = listenForTransactions()
        Task {
            await loadProducts()
        }
    }

    deinit {
        updatesTask?.cancel()
    }

    func loadProducts() async {
        guard !isLoadingProducts else { return }
        isLoadingProducts = true
        defer { isLoadingProducts = false }

        let ids = TipTierDescriptor.allTiers.map(\.id)
        do {
            let storeProducts = try await Product.products(for: ids)
            self.products = storeProducts.sorted(by: { $0.price < $1.price })
        } catch {
            // In offline or unconfigured environments, fallback descriptors are displayed
            self.products = []
        }
    }

    func purchaseTip(productID: String) async {
        errorMessage = nil
        thankYouMessage = nil

        // Ensure products are loaded
        if products.isEmpty {
            await loadProducts()
        }

        guard let product = products.first(where: { $0.id == productID }) else {
            errorMessage = "StoreKit tip product (\(productID)) is not active yet. Enable TipJarProducts.storekit in Xcode Scheme → Run → Options, or configure the product ID in App Store Connect."
            return
        }

        purchaseInProgressID = productID
        defer { purchaseInProgressID = nil }

        do {
            let result = try await product.purchase()
            switch result {
            case .success(let verification):
                switch verification {
                case .verified(let transaction):
                    await transaction.finish()
                    thankYouMessage = "Thank you for supporting Frequency Trainer! (\(product.displayName))"
                case .unverified(_, _):
                    errorMessage = "Purchase could not be verified by the App Store."
                }
            case .userCancelled:
                break
            case .pending:
                thankYouMessage = "Tip purchase is pending approval."
            @unknown default:
                break
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func listenForTransactions() -> Task<Void, Never> {
        Task.detached {
            for await result in Transaction.updates {
                if case .verified(let transaction) = result {
                    await transaction.finish()
                }
            }
        }
    }
}
