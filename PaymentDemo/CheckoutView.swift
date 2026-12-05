import SwiftUI

enum DemoPaymentMethod: String, CaseIterable, Identifiable {
    case stripe
    case storeKit

    var id: String { rawValue }

    var title: String {
        switch self {
        case .stripe: return "Card with Stripe"
        case .storeKit: return "Apple In-App Purchase"
        }
    }

    var subtitle: String {
        switch self {
        case .stripe: return "Native PaymentSheet · Stripe test mode"
        case .storeKit: return "StoreKit 2 · Local Xcode environment"
        }
    }

    var systemImage: String {
        switch self {
        case .stripe: return "creditcard.fill"
        case .storeKit: return "apple.logo"
        }
    }
}

struct CheckoutView: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var stripeService = StripePaymentService()
    @StateObject private var storeKitService = StoreKitService()
    @State private var selection: DemoPaymentMethod = .stripe
    @State private var status: PaymentStatus?

    private var isProcessing: Bool {
        stripeService.isProcessing || storeKitService.isProcessing
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header
                    orderSummary
                    methodPicker

                    if let status {
                        StatusBanner(status: status) {
                            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                                self.status = nil
                            }
                        }
                        .transition(.opacity.combined(with: .move(edge: .top)))
                    }

                    primaryAction

                    if selection == .storeKit {
                        Button("Restore StoreKit Purchase") {
                            Task {
                                status = await storeKitService.restore()
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .font(.subheadline.weight(.semibold))
                        .disabled(isProcessing)
                        .accessibilityHint("Checks the local StoreKit purchase history")
                    }

                    Text("For development testing only. Stripe accepts test cards and StoreKit uses the local Xcode environment. No real charge is possible.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.horizontal, 8)
                }
                .frame(maxWidth: 560)
                .padding(.horizontal, 20)
                .padding(.top, 16)
                .padding(.bottom, 32)
                .frame(maxWidth: .infinity)
            }
            .background(Color(uiColor: .systemGroupedBackground))
            .navigationTitle("Payment Lab")
            .navigationBarTitleDisplayMode(.inline)
            .onChange(of: selection) {
                withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                    status = nil
                }
            }
        }
        .tint(.indigo)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("TEST MODE")
                .font(.caption2.weight(.bold))
                .tracking(1.2)
                .foregroundStyle(.indigo)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.indigo.opacity(0.11), in: Capsule())

            Text("Choose how to test")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)

            Text("Compare a traditional card flow with Apple’s native in-app purchase experience.")
                .font(.body)
                .foregroundStyle(.secondary)
        }
    }

    private var orderSummary: some View {
        VStack(spacing: 16) {
            HStack(spacing: 14) {
                Image(systemName: "shippingbox.fill")
                    .font(.title2)
                    .foregroundStyle(.indigo)
                    .frame(width: 48, height: 48)
                    .background(.indigo.opacity(0.1), in: RoundedRectangle(cornerRadius: 14))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Demo Access")
                        .font(.headline)
                    Text("One-time test purchase")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 0)
            }

            Divider()

            HStack {
                Text("Test total")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                Spacer()
                Text("$99999999.99")
                    .font(.title3.bold())
                    .monospacedDigit()
                    .fixedSize()
            }
        }
        .padding(18)
        .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Demo Access, one-time test purchase, 9 dollars and 99 cents")
    }

    private var methodPicker: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Payment method")
                .font(.headline)

            ForEach(DemoPaymentMethod.allCases) { method in
                PaymentMethodRow(method: method, isSelected: selection == method) {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        selection = method
                    }
                }
            }
        }
    }

    private var primaryAction: some View {
        Button {
            Task {
                let newStatus: PaymentStatus?
                switch selection {
                case .stripe:
                    newStatus = await stripeService.pay()
                case .storeKit:
                    newStatus = await storeKitService.purchase()
                }

                if let newStatus {
                    withAnimation(reduceMotion ? nil : .easeOut(duration: 0.2)) {
                        status = newStatus
                    }
                }
            }
        } label: {
            HStack(spacing: 10) {
                if isProcessing {
                    ProgressView()
                        .tint(.white)
                } else {
                    Image(systemName: selection == .stripe ? "creditcard" : "apple.logo")
                }
                Text(isProcessing ? "Preparing test payment…" : "Continue with \(selection == .stripe ? "Stripe" : "StoreKit")")
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .frame(minHeight: 52)
        }
        .buttonStyle(.borderedProminent)
        .buttonBorderShape(.roundedRectangle(radius: 16))
        .disabled(isProcessing)
        .accessibilityHint("Opens a test payment sheet. No real charge will be made.")
    }
}

private struct PaymentMethodRow: View {
    let method: DemoPaymentMethod
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: method.systemImage)
                    .font(.title3)
                    .foregroundStyle(isSelected ? .indigo : .secondary)
                    .frame(width: 44, height: 44)
                    .background(
                        isSelected ? Color.indigo.opacity(0.11) : Color(uiColor: .tertiarySystemFill),
                        in: RoundedRectangle(cornerRadius: 13)
                    )
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 4) {
                    Text(method.title)
                        .font(.body.weight(.semibold))
                        .foregroundStyle(.primary)
                    Text(method.subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.title3)
                    .foregroundStyle(isSelected ? .indigo : Color(uiColor: .tertiaryLabel))
                    .accessibilityHidden(true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, minHeight: 72)
            .background(Color(uiColor: .secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(isSelected ? Color.indigo : Color(uiColor: .separator).opacity(0.35), lineWidth: isSelected ? 2 : 1)
            }
            .contentShape(RoundedRectangle(cornerRadius: 18))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(method.title), \(method.subtitle)")
        .accessibilityValue(isSelected ? "Selected" : "Not selected")
        .accessibilityAddTraits(isSelected ? [.isSelected] : [])
    }
}

private struct StatusBanner: View {
    let status: PaymentStatus
    let dismiss: () -> Void

    private var isSuccess: Bool {
        if case .success = status { return true }
        return false
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: status.systemImage)
                .foregroundStyle(isSuccess ? .green : .orange)
                .font(.title3)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 4) {
                Text(status.title)
                    .font(.subheadline.weight(.bold))
                Text(status.message)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 4)

            Button(action: dismiss) {
                Image(systemName: "xmark")
                    .frame(width: 32, height: 32)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Dismiss status")
        }
        .padding(16)
        .background(
            (isSuccess ? Color.green : Color.orange).opacity(0.1),
            in: RoundedRectangle(cornerRadius: 16)
        )
        .overlay {
            RoundedRectangle(cornerRadius: 16)
                .stroke((isSuccess ? Color.green : Color.orange).opacity(0.28))
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(status.title). \(status.message)")
    }
}

#Preview {
    CheckoutView()
}

