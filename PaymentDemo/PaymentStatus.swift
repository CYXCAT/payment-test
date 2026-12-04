import Foundation

enum PaymentStatus: Equatable {
    case success(String)
    case error(String)

    var title: String {
        switch self {
        case .success:
            return "Test payment complete"
        case .error:
            return "Couldn’t complete payment"
        }
    }

    var message: String {
        switch self {
        case .success(let message), .error(let message):
            return message
        }
    }

    var systemImage: String {
        switch self {
        case .success:
            return "checkmark.circle.fill"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }
}

