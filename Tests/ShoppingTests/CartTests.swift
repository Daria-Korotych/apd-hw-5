import XCTest
import CartDomain

private enum Fixture {
    static let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    static let tea = Product(id: "tea", name: "Tea", priceCents: 340)
    static let unknownID = "missing"
    static let twice = 2
}

final class CartTests: XCTestCase {
    func testNewCartIsEmpty() throws {
        let cart = Cart()
        XCTAssertEqual(cart.lines, [])
        XCTAssertEqual(try cart.subtotalCents(), 0)
    }

    func testAddsAppendInFirstAdditionOrder() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        try cart.add(Fixture.tea)
        XCTAssertEqual(cart.lines, [CartLine(product: Fixture.apple, quantity: 1),
                                    CartLine(product: Fixture.tea, quantity: 1)])
    }

    func testAddingSameProductIncrementsQuantity() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        try cart.add(Fixture.apple)
        XCTAssertEqual(cart.lines, [CartLine(product: Fixture.apple, quantity: Fixture.twice)])
    }

    func testRemoveDecrementsThenDropsLine() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        try cart.add(Fixture.apple)
        try cart.remove(id: Fixture.apple.id)
        XCTAssertEqual(cart.lines, [CartLine(product: Fixture.apple, quantity: 1)])
        try cart.remove(id: Fixture.apple.id)
        XCTAssertEqual(cart.lines, [])
    }

    func testRemoveUnknownThrowsAndKeepsCart() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        let before = cart.lines
        XCTAssertThrowsError(try cart.remove(id: Fixture.unknownID)) { error in
            XCTAssertEqual(error as? CartError, .unknownProduct)
        }
        XCTAssertEqual(cart.lines, before)
    }

    func testReaddedProductGoesToEnd() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        try cart.add(Fixture.tea)
        try cart.remove(id: Fixture.apple.id)
        try cart.add(Fixture.apple)
        XCTAssertEqual(cart.lines.map(\.product), [Fixture.tea, Fixture.apple])
    }

    func testSubtotalSumsQuantityTimesPrice() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        try cart.add(Fixture.apple)
        try cart.add(Fixture.tea)
        XCTAssertEqual(try cart.subtotalCents(), Fixture.twice * Fixture.apple.priceCents + Fixture.tea.priceCents)
    }
}
