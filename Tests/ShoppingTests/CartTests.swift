import XCTest
import CartDomain

private enum Fixture {
    static let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    static let tea = Product(id: "tea", name: "Tea", priceCents: 340)
    static let unknownID = "missing"
    static let twice = 2
    static let emptyID = Product(id: "", name: "Nameless", priceCents: 1)
    static let emptyName = Product(id: "blank", name: "", priceCents: 1)
    static let negativePrice = Product(id: "debt", name: "Debt", priceCents: -1)
    static let appleRenamed = Product(id: apple.id, name: "Green apple", priceCents: apple.priceCents)
    static let appleRepriced = Product(id: apple.id, name: apple.name, priceCents: 999)
    static let whitespaceName = Product(id: "space", name: "   ", priceCents: 1)
    static let freebie = Product(id: "freebie", name: "Freebie", priceCents: 0)
    static let maxPriced = Product(id: "max", name: "Max", priceCents: Int.max)
    static let nearMaxPriced = Product(id: "nearmax", name: "Near max", priceCents: Int.max - 1)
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

    func testInvalidProductsThrowAndKeepCart() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        for bad in [Fixture.emptyID, Fixture.emptyName, Fixture.negativePrice] {
            XCTAssertThrowsError(try cart.add(bad)) { XCTAssertEqual($0 as? CartError, .invalidProduct) }
            XCTAssertEqual(cart.lines, [CartLine(product: Fixture.apple, quantity: 1)])
        }
    }

    func testConflictingIDThrowsAndKeepsExistingLine() throws {
        var cart = Cart()
        try cart.add(Fixture.apple)
        for clash in [Fixture.appleRenamed, Fixture.appleRepriced] {
            XCTAssertThrowsError(try cart.add(clash)) { XCTAssertEqual($0 as? CartError, .invalidProduct) }
            XCTAssertEqual(cart.lines, [CartLine(product: Fixture.apple, quantity: 1)])
        }
    }

    func testWhitespaceNameAndZeroPriceAreAccepted() throws {
        var cart = Cart()
        try cart.add(Fixture.whitespaceName)
        try cart.add(Fixture.freebie)
        XCTAssertEqual(cart.lines, [CartLine(product: Fixture.whitespaceName, quantity: 1), CartLine(product: Fixture.freebie, quantity: 1)])
    }

    func testSubtotalOverflowThrows() throws {
        var multiply = Cart()
        try multiply.add(Fixture.maxPriced)
        try multiply.add(Fixture.maxPriced)
        XCTAssertThrowsError(try multiply.subtotalCents()) { XCTAssertEqual($0 as? CartError, .overflow) }

        var sum = Cart()
        try sum.add(Fixture.maxPriced)
        try sum.add(Fixture.nearMaxPriced)
        XCTAssertThrowsError(try sum.subtotalCents()) { XCTAssertEqual($0 as? CartError, .overflow) }
    }
}
