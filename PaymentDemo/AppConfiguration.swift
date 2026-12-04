import Foundation

enum AppConfiguration {
    static var backendURL: URL {
        guard
            let value = Bundle.main.object(forInfoDictionaryKey: "PAYMENT_BACKEND_URL") as? String,
            let url = URL(string: value),
            let scheme = url.scheme,
            ["http", "https"].contains(scheme)
        else {
            preconditionFailure("PAYMENT_BACKEND_URL must be a valid HTTP(S) URL in Info.plist")
        }

        return url
    }
}

