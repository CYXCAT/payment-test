import Foundation
import StripePaymentSheet
import UIKit

struct PaymentIntentResponse: Decodable, Equatable {
    let paymentIntent: String
    let publishableKey: String
}

enum StripePaymentError: LocalizedError {
    case invalidResponse
    case noPresentingViewController
    case server(String)

    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            return "The payment server returned an invalid response. Check the backend logs and try again."
        case .noPresentingViewController:
            return "The payment sheet could not be presented. Return to this screen and try again."
        case .server(let message):
            return message
        }
    }
}

@MainActor
final class StripePaymentService: ObservableObject {
    @Published private(set) var isProcessing = false

    private var paymentSheet: PaymentSheet?

    func pay() async -> PaymentStatus? {
        guard !isProcessing else { return nil }
        isProcessing = true
        defer { isProcessing = false }

        do {
            let response = try await createPaymentIntent()
            StripeAPI.defaultPublishableKey = response.publishableKey

            var configuration = PaymentSheet.Configuration()
            configuration.merchantDisplayName = "Payment Lab"
            configuration.allowsDelayedPaymentMethods = false

            let sheet = PaymentSheet(
                paymentIntentClientSecret: response.paymentIntent,
                configuration: configuration
            )
            paymentSheet = sheet

            guard let presenter = UIApplication.shared.topViewController else {
                throw StripePaymentError.noPresentingViewController
            }

            let result = await withCheckedContinuation { continuation in
                sheet.present(from: presenter) { result in
                    continuation.resume(returning: result)
                }
            }

            switch result {
            case .completed:
                return .success("Stripe confirmed the sandbox PaymentIntent. No real charge was made.")
            case .canceled:
                return nil
            case .failed(let error):
                return .error(error.localizedDescription)
            }
        } catch {
            return .error(error.localizedDescription)
        }
    }

    private func createPaymentIntent() async throws -> PaymentIntentResponse {
        let endpoint = AppConfiguration.backendURL.appending(path: "api/payment-intent")
        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.timeoutInterval = 20

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let httpResponse = response as? HTTPURLResponse else {
            throw StripePaymentError.invalidResponse
        }

        guard (200..<300).contains(httpResponse.statusCode) else {
            let detail = (try? JSONDecoder().decode(ServerErrorResponse.self, from: data).detail)
            throw StripePaymentError.server(
                detail ?? "The payment server returned HTTP \(httpResponse.statusCode). Check its configuration and try again."
            )
        }

        return try JSONDecoder().decode(PaymentIntentResponse.self, from: data)
    }
}

private struct ServerErrorResponse: Decodable {
    let detail: String
}

private extension UIApplication {
    var topViewController: UIViewController? {
        let scene = connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }
        let root = scene?.windows.first(where: \.isKeyWindow)?.rootViewController
        return root?.topmostPresentedViewController
    }
}

private extension UIViewController {
    var topmostPresentedViewController: UIViewController {
        if let presentedViewController {
            return presentedViewController.topmostPresentedViewController
        }
        if let navigationController = self as? UINavigationController,
           let visibleViewController = navigationController.visibleViewController {
            return visibleViewController.topmostPresentedViewController
        }
        if let tabBarController = self as? UITabBarController,
           let selectedViewController = tabBarController.selectedViewController {
            return selectedViewController.topmostPresentedViewController
        }
        return self
    }
}

