import Foundation
import XCTest
@testable import OTPKit

final class GraphQLItineraryFareMappingTests: XCTestCase {
    private func decodeItinerary(from fileName: String) throws -> Itinerary {
        let data = Fixtures.loadData(file: "bc17/\(fileName)")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let envelope = try decoder.decode(GraphQLEnvelope<GraphQLPlanData>.self, from: data)
        let plan = try XCTUnwrap(envelope.data?.plan)
        return try XCTUnwrap(plan.itineraries.first?.toItinerary())
    }

    private func fareProducts(onLegIndex legIndex: Int, in itinerary: Itinerary) -> [FareProduct] {
        guard let groups = itinerary.fare?.legProducts else { return [] }
        return groups.filter { $0.legIndices.contains(legIndex) }.flatMap(\.products)
    }

    // MARK: - Live BC-17 shapes (GraphQL wire, reduced fixtures)

    func testBC17GraphQL_singleBus_leg1_euro270() throws {
        let itinerary = try decodeItinerary(from: "graphql_bc17_single_bus_itinerary1.redacted.json")
        let busLeg = try XCTUnwrap(itinerary.legs.first { $0.mode == "BUS" && $0.from.stopId == "9:348" })
        XCTAssertEqual(busLeg.routeShortName, "47")

        let products = fareProducts(onLegIndex: 1, in: itinerary)
        XCTAssertEqual(products.count, 1)
        XCTAssertEqual(products[0].id, "9:111")
        XCTAssertEqual(products[0].amount?.cents, 270)
        XCTAssertEqual(products[0].amount?.currency.currencyCode, "EUR")
        XCTAssertTrue(fareProducts(onLegIndex: 0, in: itinerary).isEmpty)
    }

    func testBC17GraphQL_transfer_separateUseIds_500_and_270() throws {
        let itinerary = try decodeItinerary(from: "graphql_bc17_transfer_itinerary3.redacted.json")
        let buses = itinerary.legs.enumerated().filter { $0.element.mode == "BUS" }
        XCTAssertEqual(buses.count, 2)
        XCTAssertEqual(buses[0].element.routeShortName, "25")
        XCTAssertEqual(buses[1].element.routeShortName, "13")

        XCTAssertEqual(itinerary.fare?.legProducts.count, 2)

        let legOne = fareProducts(onLegIndex: 1, in: itinerary)
        XCTAssertEqual(legOne.count, 1)
        XCTAssertEqual(legOne[0].id, "5:741_5007_7973_1")
        XCTAssertEqual(legOne[0].amount?.cents, 500)

        let legThree = fareProducts(onLegIndex: 3, in: itinerary)
        XCTAssertEqual(legThree.count, 1)
        XCTAssertEqual(legThree[0].id, "9:111")
        XCTAssertEqual(legThree[0].amount?.cents, 270)

        XCTAssertTrue(fareProducts(onLegIndex: 0, in: itinerary).isEmpty)
        XCTAssertTrue(fareProducts(onLegIndex: 2, in: itinerary).isEmpty)
    }

    // MARK: - FareProductUse.id grouping (synthetic wire)

    func testSharedCharge_sameUseId_spansLegIndices() throws {
        let itinerary = try decodeSyntheticItinerary(
            fareRows: [
                (0, "use-day-pass", "day-pass", 7.7),
                (2, "use-day-pass", "day-pass", 7.7)
            ]
        )
        XCTAssertEqual(itinerary.fare?.legProducts.count, 1)
        let group = try XCTUnwrap(itinerary.fare?.legProducts.first)
        XCTAssertEqual(group.legIndices, [0, 2])
        XCTAssertEqual(group.products.count, 1)
        XCTAssertEqual(group.products[0].id, "day-pass")
        XCTAssertEqual(group.products[0].amount?.cents, 770)
    }

    func testConflictingUseId_thirdOccurrenceDoesNotRestore_invalidatedCharge() throws {
        let itinerary = try decodeSyntheticItinerary(
            fareRows: [
                (0, "use-conflict", "ticket-a", 2.0),
                (1, "use-conflict", "ticket-b", 3.0),
                (2, "use-conflict", "ticket-a", 2.0),
                (3, "use-ok", "other", 1.5)
            ]
        )
        XCTAssertTrue(fareProducts(onLegIndex: 0, in: itinerary).isEmpty)
        XCTAssertTrue(fareProducts(onLegIndex: 1, in: itinerary).isEmpty)
        XCTAssertTrue(fareProducts(onLegIndex: 2, in: itinerary).isEmpty)

        XCTAssertEqual(itinerary.fare?.legProducts.count, 1)
        let group = try XCTUnwrap(itinerary.fare?.legProducts.first)
        XCTAssertEqual(group.legIndices, [3])
        XCTAssertEqual(group.products.first?.amount?.cents, 150)
    }

    func testMonetaryConversion_overflowYieldsNilAmount_keepsOtherFares() throws {
        XCTAssertNil(
            GraphQLItineraryFareBuilder.monetaryAmount(
                from: GraphQLMoney(amount: Double(Int.max), currency: GraphQLCurrency(code: "EUR", digits: 2))
            )
        )

        let itinerary = try decodeSyntheticItinerary(
            fareRows: [
                (0, "use-huge", "too-big", Double(Int.max)),
                (1, "use-ok", "ok", 2.7)
            ]
        )
        XCTAssertNil(fareProducts(onLegIndex: 0, in: itinerary).first?.amount)
        XCTAssertEqual(fareProducts(onLegIndex: 1, in: itinerary).first?.amount?.cents, 270)
    }

    func testSeparateCharges_sameProductId_differentUseIds() throws {
        let itinerary = try decodeSyntheticItinerary(
            fareRows: [
                (1, "use-a", "single-ticket", 2.7),
                (3, "use-b", "single-ticket", 2.7)
            ]
        )
        XCTAssertEqual(itinerary.fare?.legProducts.count, 2)
        let groups = try XCTUnwrap(itinerary.fare?.legProducts)
        XCTAssertEqual(Set(groups.map(\.legIndices)), [[1], [3]])
    }

    func testMissingVersusZeroPrices() throws {
        let itinerary = try decodeSyntheticItinerary(
            fareRows: [
                (0, "use-free", "free-ride", 0.0),
                (1, "use-unknown", "unknown-price", nil)
            ]
        )
        let free = fareProducts(onLegIndex: 0, in: itinerary)
        XCTAssertEqual(free[0].amount?.cents, 0)
        XCTAssertNil(fareProducts(onLegIndex: 1, in: itinerary)[0].amount)
    }

    func testMalformedFareRows_dropsBadEntries_keepsItinerary() throws {
        let json = """
        {
          "data": {
            "plan": {
              "date": 1,
              "from": { "name": "A", "lon": 0, "lat": 0, "vertexType": "NORMAL" },
              "to": { "name": "B", "lon": 0, "lat": 0, "vertexType": "NORMAL" },
              "routingErrors": [],
              "itineraries": [{
                "duration": 10,
                "startTime": 1,
                "endTime": 2,
                "walkTime": 0,
                "waitingTime": 0,
                "walkDistance": 0,
                "numberOfTransfers": 0,
                "legs": [{
                  "startTime": 1,
                  "endTime": 2,
                  "mode": "BUS",
                  "from": { "lon": 0, "lat": 0 },
                  "to": { "lon": 0, "lat": 0 },
                  "distance": 0,
                  "duration": 1,
                  "fareProducts": [
                    { "id": "ok-use", "product": { "id": "ok", "price": { "amount": 1.5, "currency": { "code": "EUR", "digits": 2 } } } },
                    { "id": 12, "product": { "id": "bad-id-type" } },
                    { "product": "not-an-object" }
                  ]
                }]
              }]
            }
          }
        }
        """.data(using: .utf8)!
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let envelope = try decoder.decode(GraphQLEnvelope<GraphQLPlanData>.self, from: json)
        let itinerary = try XCTUnwrap(envelope.data?.plan?.itineraries.first?.toItinerary())
        XCTAssertEqual(itinerary.duration, 10)
        XCTAssertEqual(itinerary.fare?.legProducts.count, 1)
        XCTAssertEqual(itinerary.fare?.legProducts.first?.products.first?.amount?.cents, 150)
    }

    func testGraphQLPlanWithoutFareFields_decodesNilFare() throws {
        let data = Fixtures.loadData(file: "graphql_plan_success.json")
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let envelope = try decoder.decode(GraphQLEnvelope<GraphQLPlanData>.self, from: data)
        let itinerary = try XCTUnwrap(envelope.data?.plan?.itineraries.first?.toItinerary())
        XCTAssertNil(itinerary.fare)
        XCTAssertFalse(itinerary.legs.isEmpty)
    }

    func testMonetaryConversion_respectsCurrencyDigits() {
        let money = GraphQLMoney(amount: 2.7, currency: GraphQLCurrency(code: "EUR", digits: 2))
        let amount = GraphQLItineraryFareBuilder.monetaryAmount(from: money)
        XCTAssertEqual(amount?.cents, 270)
    }

    // MARK: - Helpers

    private func decodeSyntheticItinerary(
        fareRows: [(legIndex: Int, useId: String, productId: String, amount: Double?)]
    ) throws -> Itinerary {
        var legsByIndex: [Int: [[String: Any]]] = [:]
        for row in fareRows {
            var product: [String: Any] = [
                "id": row.productId,
                "name": "regular"
            ]
            if let amount = row.amount {
                product["price"] = ["amount": amount, "currency": ["code": "EUR", "digits": 2]]
            }
            let use: [String: Any] = [
                "id": row.useId,
                "product": product
            ]
            legsByIndex[row.legIndex, default: []].append(use)
        }

        let maxIndex = fareRows.map(\.legIndex).max() ?? 0
        var legs: [[String: Any]] = []
        for index in 0...maxIndex {
            let uses = legsByIndex[index] ?? []
            legs.append([
                "startTime": 1,
                "endTime": 2,
                "mode": "BUS",
                "from": ["lon": 0.0, "lat": 0.0],
                "to": ["lon": 0.0, "lat": 0.0],
                "distance": 0.0,
                "duration": 1.0,
                "fareProducts": uses
            ])
        }

        let payload: [String: Any] = [
            "data": [
                "plan": [
                    "date": 1,
                    "from": ["name": "A", "lon": 0.0, "lat": 0.0, "vertexType": "NORMAL"],
                    "to": ["name": "B", "lon": 0.0, "lat": 0.0, "vertexType": "NORMAL"],
                    "routingErrors": [],
                    "itineraries": [[
                        "duration": 10,
                        "startTime": 1,
                        "endTime": 2,
                        "walkTime": 0,
                        "waitingTime": 0,
                        "walkDistance": 0,
                        "numberOfTransfers": 0,
                        "legs": legs
                    ]]
                ]
            ]
        ]

        let data = try JSONSerialization.data(withJSONObject: payload)
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .millisecondsSince1970
        let envelope = try decoder.decode(GraphQLEnvelope<GraphQLPlanData>.self, from: data)
        return try XCTUnwrap(envelope.data?.plan?.itineraries.first?.toItinerary())
    }
}