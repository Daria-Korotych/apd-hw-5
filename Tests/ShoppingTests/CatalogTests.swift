import XCTest
import Foundation
import CartDomain
import CatalogData

private enum Fixture {
    static let appleID = "apple"
    static let appleName = "Apple"
    static let applePrice = 125
    static let teaID = "tea"
    static let teaName = "Tea"
    static let teaPrice = 340
    static let apple = Product(id: appleID, name: appleName, priceCents: applePrice)
    static let tea = Product(id: teaID, name: teaName, priceCents: teaPrice)
    static let expected = [apple, tea]

    static let validJSON = Data(#"[{"id":"apple","name":"Apple","priceCents":125},{"id":"tea","name":"Tea","priceCents":340}]"#.utf8)
    static let malformedJSON = Data(#"[{"id":"#.utf8)
    static let missingKeyJSON = Data(#"[{"id":"apple","name":"Apple"}]"#.utf8)
    static let wrongKeyJSON = Data(#"[{"id":"apple","name":"Apple","price":125}]"#.utf8)
    static let emptyArrayJSON = Data("[]".utf8)
    static let objectJSON = Data(#"{"id":"apple","name":"Apple","priceCents":125}"#.utf8)

    static let loadsPerTest = 2

    struct TransportError: Error, Equatable {}

    final class Counter {
        var value = 0
    }
}

final class CatalogTests: XCTestCase {
    func testLocalDecodesInOrder() throws {
        XCTAssertEqual(try LocalCatalog(data: Fixture.validJSON).load(), Fixture.expected)
    }

    func testLocalDecodingFailuresPropagate() {
        for data in [Fixture.malformedJSON, Fixture.missingKeyJSON, Fixture.wrongKeyJSON] {
            XCTAssertThrowsError(try LocalCatalog(data: data).load()) { XCTAssertTrue($0 is DecodingError) }
        }
    }

    func testLocalEmptyArray() throws {
        XCTAssertEqual(try LocalCatalog(data: Fixture.emptyArrayJSON).load(), [])
    }

    func testRemoteCallsFetchOncePerLoad() throws {
        let counter = Fixture.Counter()
        let catalog = RemoteCatalog(fetch: {
            counter.value += 1
            return Fixture.validJSON
        })
        for _ in 0..<Fixture.loadsPerTest {
            XCTAssertEqual(try catalog.load(), Fixture.expected)
        }
        XCTAssertEqual(counter.value, Fixture.loadsPerTest)
    }

    func testRemoteTransportErrorPropagates() {
        let catalog = RemoteCatalog(fetch: { throw Fixture.TransportError() })
        XCTAssertThrowsError(try catalog.load()) {
            XCTAssertEqual($0 as? Fixture.TransportError, Fixture.TransportError())
        }
    }

    func testRemoteDecodingErrorPropagates() {
        let catalog = RemoteCatalog(fetch: { Fixture.malformedJSON })
        XCTAssertThrowsError(try catalog.load()) { XCTAssertTrue($0 is DecodingError) }
    }

    func testTopLevelObjectFailsToDecode() {
        let catalog = RemoteCatalog(fetch: { Fixture.objectJSON })
        XCTAssertThrowsError(try catalog.load()) { XCTAssertTrue($0 is DecodingError) }
    }
}
