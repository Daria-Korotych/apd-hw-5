import XCTest
import CartDomain

private enum Fixture {
    static let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    static let maxPriced = Product(id: "max", name: "Max", priceCents: Int.max)
    static let subtotal = 250
    static let discount = 50
    static let discountedTotal = 200
    static let noDiscount = 0
    static let fullDiscount = subtotal
    static let fullDiscountTotal = 0
    static let excessiveDiscount = subtotal + 1
    static let negativeDiscount = -1
    static let smallestPositiveDiscount = 1
    static let emptyTotal = 0

    static func appleCart() throws -> Cart {
        var cart = Cart()
        try cart.add(apple)
        try cart.add(apple)
        return cart
    }

    static func overflowingCart() throws -> Cart {
        var cart = Cart()
        try cart.add(maxPriced)
        try cart.add(maxPriced)
        return cart
    }
}

private final class RecordingStrategy: DiscountStrategy {
    let discount: Int
    private(set) var receivedSubtotals: [Int] = []
    init(discount: Int) { self.discount = discount }
    func discountCents(for subtotalCents: Int) -> Int {
        receivedSubtotals.append(subtotalCents)
        return discount
    }
}

final class CheckoutTests: XCTestCase {
    func testSubtractsDiscount() throws {
        let total = try checkoutTotal(cart: Fixture.appleCart(), strategy: RecordingStrategy(discount: Fixture.discount))
        XCTAssertEqual(total, Fixture.discountedTotal)
    }

    func testStrategyAskedOnceWithSubtotal() throws {
        let strategy = RecordingStrategy(discount: Fixture.discount)
        _ = try checkoutTotal(cart: Fixture.appleCart(), strategy: strategy)
        XCTAssertEqual(strategy.receivedSubtotals, [Fixture.subtotal])
    }

    func testZeroAndFullDiscount() throws {
        let cart = try Fixture.appleCart()
        XCTAssertEqual(try checkoutTotal(cart: cart, strategy: RecordingStrategy(discount: Fixture.noDiscount)), Fixture.subtotal)
        XCTAssertEqual(try checkoutTotal(cart: cart, strategy: RecordingStrategy(discount: Fixture.fullDiscount)), Fixture.fullDiscountTotal)
    }

    func testInvalidDiscountsThrow() throws {
        let cart = try Fixture.appleCart()
        for discount in [Fixture.negativeDiscount, Fixture.excessiveDiscount] {
            XCTAssertThrowsError(try checkoutTotal(cart: cart, strategy: RecordingStrategy(discount: discount))) {
                XCTAssertEqual($0 as? CheckoutError, .invalidDiscount)
            }
        }
    }

    func testEmptyCartBoundaries() throws {
        let cart = Cart()
        XCTAssertEqual(try checkoutTotal(cart: cart, strategy: RecordingStrategy(discount: Fixture.noDiscount)), Fixture.emptyTotal)
        XCTAssertThrowsError(try checkoutTotal(cart: cart, strategy: RecordingStrategy(discount: Fixture.smallestPositiveDiscount))) {
            XCTAssertEqual($0 as? CheckoutError, .invalidDiscount)
        }
    }

    func testCartOverflowPropagatesWithoutAskingStrategy() throws {
        let strategy = RecordingStrategy(discount: Fixture.discount)
        XCTAssertThrowsError(try checkoutTotal(cart: Fixture.overflowingCart(), strategy: strategy)) {
            XCTAssertEqual($0 as? CartError, .overflow)
        }
        XCTAssertEqual(strategy.receivedSubtotals, [])
    }
}
