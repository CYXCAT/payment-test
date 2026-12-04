import XCTest
@testable import PaymentDemo

final class PaymentDemoTests: XCTestCase {
    func testPaymentIntentResponseDecodesBackendContract() throws {
        let data = #"{"paymentIntent":"pi_test_secret_demo","publishableKey":"pk_test_demo"}"#.data(using: .utf8)!

        let response = try JSONDecoder().decode(PaymentIntentResponse.self, from: data)

        XCTAssertEqual(response.paymentIntent, "pi_test_secret_demo")
        XCTAssertEqual(response.publishableKey, "pk_test_demo")
    }

    @MainActor
    func testStoreKitProductIdentifierMatchesConfiguration() {
        XCTAssertEqual(StoreKitService.productID, "com.paymentlab.demo.access")
    }
}

