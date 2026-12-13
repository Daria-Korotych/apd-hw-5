import XCTest
import CartDomain
import CatalogData
import ShoppingApp

private enum Fixture {
    static let apple = Product(id: "apple", name: "Apple", priceCents: 125)
    static let tea = Product(id: "tea", name: "Tea", priceCents: 340)
    static let appleDuplicate = Product(id: apple.id, name: "Second apple", priceCents: apple.priceCents)
    static let negativePriced = Product(id: "bad", name: "Bad", priceCents: -1)
    static let unknownID = "missing"
    static let once = 1
    struct LoadError: Error {}
}

private final class StubSource: CatalogSource {
    var result: Result<[Product], Error>
    private(set) var loadCount = 0
    weak var shop: Shop?
    private(set) var stateSeenDuringLoad: CatalogState?

    init(_ result: Result<[Product], Error>) { self.result = result }

    func load() throws -> [Product] {
        loadCount += 1
        stateSeenDuringLoad = shop?.catalogState
        return try result.get()
    }
}

final class ShopTests: XCTestCase {
    private func makeShop(_ result: Result<[Product], Error>) -> (Shop, StubSource) {
        let source = StubSource(result)
        let shop = Shop(source: source)
        source.shop = shop
        return (shop, source)
    }

    private func loadedShop(_ products: [Product]) -> (Shop, StubSource) {
        let (shop, source) = makeShop(.success(products))
        shop.reload()
        return (shop, source)
    }

    func testInitialStateIsIdleWithEmptyCart() {
        let (shop, source) = makeShop(.success([]))
        XCTAssertEqual(shop.catalogState, .idle)
        XCTAssertEqual(shop.cart.lines, [])
        XCTAssertEqual(source.loadCount, 0)
    }

    func testReloadLoadsProductsCallingSourceOnce() {
        let (shop, source) = loadedShop([Fixture.apple, Fixture.tea])
        XCTAssertEqual(shop.catalogState, .loaded([Fixture.apple, Fixture.tea]))
        XCTAssertEqual(source.loadCount, 1)
    }

    func testReloadWithEmptyCatalogIsLoaded() {
        let (shop, _) = loadedShop([])
        XCTAssertEqual(shop.catalogState, .loaded([]))
    }

    func testLoadingIsObservableInsideSource() {
        let (_, source) = loadedShop([Fixture.apple])
        XCTAssertEqual(source.stateSeenDuringLoad, .loading)
    }

    func testFailingSourceSetsFailedAndAddThrows() {
        let (shop, _) = makeShop(.failure(Fixture.LoadError()))
        shop.reload()
        XCTAssertEqual(shop.catalogState, .failed)
        XCTAssertThrowsError(try shop.add(id: Fixture.apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
    }

    func testAddWhileIdleThrowsUnknownProduct() {
        let (shop, _) = makeShop(.success([Fixture.apple]))
        XCTAssertThrowsError(try shop.add(id: Fixture.apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
    }

    func testAddKnownIDUpdatesCartAndUnknownThrows() throws {
        let (shop, _) = loadedShop([Fixture.apple, Fixture.tea])
        try shop.add(id: Fixture.apple.id)
        let expected = [CartLine(product: Fixture.apple, quantity: Fixture.once)]
        XCTAssertEqual(shop.cart.lines, expected)
        XCTAssertThrowsError(try shop.add(id: Fixture.unknownID)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
        XCTAssertEqual(shop.cart.lines, expected)
    }

    func testAddUsesFirstProductWithID() throws {
        let (shop, _) = loadedShop([Fixture.apple, Fixture.appleDuplicate])
        try shop.add(id: Fixture.apple.id)
        XCTAssertEqual(shop.cart.lines, [CartLine(product: Fixture.apple, quantity: Fixture.once)])
    }

    func testReloadNeverTouchesCart() throws {
        let (shop, source) = loadedShop([Fixture.apple])
        try shop.add(id: Fixture.apple.id)
        let expected = [CartLine(product: Fixture.apple, quantity: Fixture.once)]
        shop.reload()
        XCTAssertEqual(shop.cart.lines, expected)
        source.result = .failure(Fixture.LoadError())
        shop.reload()
        XCTAssertEqual(shop.cart.lines, expected)
    }

    func testFailedReloadAfterSuccessDropsProducts() {
        let (shop, source) = loadedShop([Fixture.apple])
        source.result = .failure(Fixture.LoadError())
        shop.reload()
        XCTAssertEqual(shop.catalogState, .failed)
        XCTAssertThrowsError(try shop.add(id: Fixture.apple.id)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
    }

    func testRemoveWorksInAnyCatalogState() throws {
        let (shop, source) = loadedShop([Fixture.apple])
        try shop.add(id: Fixture.apple.id)
        source.result = .failure(Fixture.LoadError())
        shop.reload()
        try shop.remove(id: Fixture.apple.id)
        XCTAssertEqual(shop.cart.lines, [])
        XCTAssertThrowsError(try shop.remove(id: Fixture.unknownID)) {
            XCTAssertEqual($0 as? CartError, .unknownProduct)
        }
    }

    func testAddOfInvalidCatalogProductThrowsInvalidProduct() {
        let (shop, _) = loadedShop([Fixture.negativePriced])
        XCTAssertThrowsError(try shop.add(id: Fixture.negativePriced.id)) {
            XCTAssertEqual($0 as? CartError, .invalidProduct)
        }
        XCTAssertEqual(shop.cart.lines, [])
    }
}
