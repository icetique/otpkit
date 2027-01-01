import Foundation
import XCTest
@testable import OTPKit

final class ItineraryFareDecodingTests: XCTestCase {
    private func decodeItinerary(atIndex index: Int, from fileName: String) throws -> Itinerary {
        let data = Fixtures.loadData(file: "bc17/\(fileName)")
        let response = try JSONDecoder.otpDecoder().decode(OTPResponse.self, from: data)
        let itineraries = try XCTUnwrap(response.plan?.itineraries)
        XCTAssertGreaterThan(itineraries.count, index)
        return itineraries[index]
    }

    private func products(onLegIndex legIndex: Int, in itinerary: Itinerary) -> [FareProduct] {
        guard let groups = itinerary.fare?.legProducts else { return [] }
        return groups.filter { $0.legIndices.contains(legIndex) }.flatMap(\.products)
    }

    // MARK: - BC-17 staging fixtures (redacted)

    func testBC17Staging_singleBus_itinerary1_route47() throws {
        let itinerary = try decodeItinerary(atIndex: 1, from: "bc17-staging-transfer-app-default.redacted.json")
        let busLeg = try XCTUnwrap(itinerary.legs.first { $0.mode == "BUS" && $0.from.stopId == "9:348" })
        XCTAssertEqual(busLeg.routeShortName, "47")

        let products = products(onLegIndex: 1, in: itinerary)
        XCTAssertEqual(products.count, 1)
        XCTAssertEqual(products[0].id, "9:111")
        XCTAssertEqual(products[0].amount?.cents, 270)
        XCTAssertEqual(products[0].amount?.currency.currencyCode, "EUR")
    }

    func testBC17Staging_transferProbe_itinerary3_routes25and13() throws {
        let itinerary = try decodeItinerary(atIndex: 3, from: "bc17-staging-transfer-probe-num8.redacted.json")
        let busLegs = itinerary.legs.enumerated().filter { $0.element.mode == "BUS" }
        XCTAssertEqual(busLegs.count, 2)
        XCTAssertEqual(busLegs[0].element.routeShortName, "25")
        XCTAssertEqual(busLegs[1].element.routeShortName, "13")

        let legOne = products(onLegIndex: 1, in: itinerary)
        XCTAssertEqual(legOne.count, 1)
        XCTAssertEqual(legOne[0].id, "5:741_5007_7973_1")
        XCTAssertEqual(legOne[0].amount?.cents, 500)
        XCTAssertEqual(legOne[0].amount?.currency.currencyCode, "EUR")

        let legThree = products(onLegIndex: 3, in: itinerary)
        XCTAssertEqual(legThree.count, 1)
        XCTAssertEqual(legThree[0].id, "9:111")
        XCTAssertEqual(legThree[0].amount?.cents, 270)
        XCTAssertEqual(legThree[0].amount?.currency.currencyCode, "EUR")
    }

    // MARK: - Synthetic payload shapes

    func testSharedProductSpanningTwoLegIndices() throws {
        let json = """
        {
          "duration": 600,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 600,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 1,
          "legs": [],
          "fare": {
            "legProducts": [
              {
                "legIndices": [1, 3],
                "products": [
                  {
                    "id": "transfer-pass",
                    "name": "regular",
                    "amount": {
                      "cents": 770,
                      "currency": { "currencyCode": "EUR", "symbol": "€" }
                    }
                  }
                ]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let itinerary = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        let group = try XCTUnwrap(itinerary.fare?.legProducts.first)
        XCTAssertEqual(group.legIndices, [1, 3])
        XCTAssertEqual(group.products.count, 1)
        XCTAssertEqual(group.products[0].id, "transfer-pass")
    }

    func testMultipleProductsInOneGroup() throws {
        let json = """
        {
          "duration": 600,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 600,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 0,
          "legs": [],
          "fare": {
            "legProducts": [
              {
                "legIndices": [1],
                "products": [
                  { "id": "a", "name": "regular", "amount": { "cents": 100, "currency": { "currencyCode": "EUR" } } },
                  { "id": "b", "name": "concession", "amount": { "cents": 50, "currency": { "currencyCode": "EUR" } } }
                ]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let itinerary = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        XCTAssertEqual(itinerary.fare?.legProducts.first?.products.count, 2)
    }

    func testZeroCentsIsPreserved_andMissingAmountIsNil() throws {
        let json = """
        {
          "duration": 1,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 1,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 0,
          "legs": [],
          "fare": {
            "legProducts": [
              {
                "legIndices": [0],
                "products": [
                  { "id": "free", "name": "regular", "amount": { "cents": 0, "currency": { "currencyCode": "EUR" } } },
                  { "id": "unknown", "name": "regular" }
                ]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let itinerary = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        let products = try XCTUnwrap(itinerary.fare?.legProducts.first?.products)
        XCTAssertEqual(products[0].amount?.cents, 0)
        XCTAssertNil(products[1].amount)
    }

    func testMixedCurrenciesInSeparateGroups() throws {
        let json = """
        {
          "duration": 1,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 1,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 1,
          "legs": [],
          "fare": {
            "legProducts": [
              {
                "legIndices": [1],
                "products": [
                  { "id": "usd", "amount": { "cents": 200, "currency": { "currencyCode": "USD" } } }
                ]
              },
              {
                "legIndices": [2],
                "products": [
                  { "id": "eur", "amount": { "cents": 300, "currency": { "currencyCode": "EUR" } } }
                ]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let itinerary = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        XCTAssertEqual(itinerary.fare?.legProducts.count, 2)
        XCTAssertEqual(itinerary.fare?.legProducts[0].products.first?.amount?.currency.currencyCode, "USD")
        XCTAssertEqual(itinerary.fare?.legProducts[1].products.first?.amount?.currency.currencyCode, "EUR")
    }

    func testLegacyFareOnlyDecodesWithoutLegProducts() throws {
        let data = Fixtures.loadData(file: "plan_basic_case.json")
        let response = try JSONDecoder.otpDecoder().decode(OTPResponse.self, from: data)
        let itinerary = try XCTUnwrap(response.plan?.itineraries.first)
        XCTAssertNotNil(itinerary.fare)
        XCTAssertTrue(itinerary.fare?.legProducts.isEmpty ?? false)
    }

    func testAbsentFareKey_decodesNilFare() throws {
        let json = """
        {
          "duration": 1,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 1,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 0,
          "legs": []
        }
        """.data(using: .utf8)!
        let bare = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        XCTAssertNil(bare.fare)
    }

    func testMalformedOptionalFare_doesNotDiscardItinerary() throws {
        let json = """
        {
          "duration": 99,
          "startTime": 1,
          "endTime": 2,
          "walkTime": 0,
          "transitTime": 99,
          "waitingTime": 0,
          "walkDistance": 0,
          "walkLimitExceeded": false,
          "elevationLost": 0,
          "elevationGained": 0,
          "transfers": 0,
          "legs": [],
          "fare": {
            "legProducts": [
              { "legIndices": "not-an-array", "products": [] },
              {
                "legIndices": [1],
                "products": [
                  { "id": "ok", "amount": { "cents": 10, "currency": { "currencyCode": "EUR" } } },
                  { "products": "broken" }
                ]
              }
            ]
          }
        }
        """.data(using: .utf8)!
        let itinerary = try JSONDecoder.otpDecoder().decode(Itinerary.self, from: json)
        XCTAssertEqual(itinerary.duration, 99)
        XCTAssertEqual(itinerary.fare?.legProducts.count, 1)
        XCTAssertEqual(itinerary.fare?.legProducts.first?.products.count, 1)
        XCTAssertEqual(itinerary.fare?.legProducts.first?.products.first?.id, "ok")
    }
}