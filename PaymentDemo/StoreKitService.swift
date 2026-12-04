import Foundation
import StoreKit

@MainActor
final class StoreKitService: ObservableObject {
    static let productID = "com.paymentlab.demo.access"

    @Published private(set) var isProcessing = false

    func purchase() async -> PaymentStatus? {
        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            guard let product = try await Product.products(for: [Self.productID]).first else {
                return .error("The local StoreKit product could not be loaded. Run the PaymentDemo scheme with Products.storekit enabled.")
            }

            switch try await product.purchase() {
            case .success(let verification):
                let transaction = try checkVerified(verification)
                await transaction.finish()
                return .success("StoreKit completed the local Xcode transaction. No real charge was made.")
            case .pending:
                return .success("The StoreKit test transaction is pending approval.")
            case .userCancelled:
                return nil
            @unknown default:
                return .error("StoreKit returned an unknown purchase result. Try again from Xcode.")
            }
        } catch {
            return .error(error.localizedDescription)
        }
    }

    func restore() async -> PaymentStatus {
        guard !isProcessing else {
            return .error("A StoreKit operation is already in progress.")
        }
        isProcessing = true
        defer { isProcessing = false }

        do {
            try await AppStore.sync()
            return .success("StoreKit finished checking local purchase history.")
        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func checkVerified<T>(_ result: VerificationResult<T>) throws -> T {
        switch result {
        case .verified(let value):
            return value
        case .unverified(_, let error):
            throw error
        }
    }
}

