/*
 * Copyright (C) Open Transit Software Foundation
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy of the License at
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by applicable law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for the specific language governing permissions and
 * limitations under the License.
 */

import Foundation

struct GraphQLFareProductUse: Decodable {
    let id: String?
    let product: GraphQLFareProduct?
}

struct GraphQLFareProduct: Decodable {
    let id: String?
    let name: String?
    let price: GraphQLMoney?
}

struct GraphQLMoney: Decodable {
    let amount: Double
    let currency: GraphQLCurrency?
}

struct GraphQLCurrency: Decodable {
    let code: String?
    let digits: Int?
}

/// Builds REST-shaped `ItineraryFare.legProducts` from GTFS GraphQL `Leg.fareProducts`.
enum GraphQLItineraryFareBuilder {
    private struct UseCharge {
        var legIndices: Set<Int>
        var product: FareProduct
    }

  /// Groups `FareProductUse` rows by use id when present; otherwise each row is its own charge.
    static func buildItineraryFare(legs: [GraphQLLeg]) -> ItineraryFare? {
        var byUseID: [String: UseCharge] = [:]
        var invalidatedUseIDs: Set<String> = []
        var unkeyedCharges: [UseCharge] = []

        for (legIndex, leg) in legs.enumerated() {
            let uses = leg.decodedFareProducts
            guard !uses.isEmpty else { continue }

            for use in uses {
                guard let product = fareProduct(from: use) else { continue }

                if let useID = use.id?.trimmingCharacters(in: .whitespacesAndNewlines), !useID.isEmpty {
                    if invalidatedUseIDs.contains(useID) {
                        continue
                    }
                    if var existing = byUseID[useID] {
                        if !sameProductIdentity(existing.product, product) {
                            invalidatedUseIDs.insert(useID)
                            byUseID.removeValue(forKey: useID)
                            continue
                        }
                        existing.legIndices.insert(legIndex)
                        byUseID[useID] = existing
                    } else {
                        byUseID[useID] = UseCharge(legIndices: [legIndex], product: product)
                    }
                } else {
                    unkeyedCharges.append(UseCharge(legIndices: [legIndex], product: product))
                }
            }
        }

        var groups: [FareLegProductGroup] = []
        groups.reserveCapacity(byUseID.count + unkeyedCharges.count)

        for charge in byUseID.values {
            groups.append(
                FareLegProductGroup(
                    legIndices: charge.legIndices.sorted(),
                    products: [charge.product]
                )
            )
        }

        for charge in unkeyedCharges {
            groups.append(
                FareLegProductGroup(
                    legIndices: charge.legIndices.sorted(),
                    products: [charge.product]
                )
            )
        }

        guard !groups.isEmpty else { return nil }

        groups.sort { ($0.legIndices.min() ?? 0) < ($1.legIndices.min() ?? 0) }
        return ItineraryFare(legProducts: groups)
    }

    private static func sameProductIdentity(_ lhs: FareProduct, _ rhs: FareProduct) -> Bool {
        if lhs.id != rhs.id { return false }
        if let left = lhs.amount, let right = rhs.amount {
            return left.cents == right.cents && left.currency.currencyCode == right.currency.currencyCode
        }
        return lhs.amount == nil && rhs.amount == nil
    }

    private static func fareProduct(from use: GraphQLFareProductUse) -> FareProduct? {
        guard let wire = use.product else { return nil }
        let amount = wire.price.flatMap(monetaryAmount(from:))
        guard wire.id != nil || wire.name != nil || amount != nil else { return nil }
        return FareProduct(id: wire.id, name: wire.name, amount: amount)
    }

    static func monetaryAmount(from money: GraphQLMoney) -> FareMonetaryAmount? {
        let digits = money.currency?.digits ?? 2
        guard digits >= 0, digits <= 6 else { return nil }

        let scale = pow(10.0, Double(digits))
        let scaled = money.amount * scale
        guard scaled.isFinite else { return nil }

        let rounded = scaled.rounded()
        guard let cents = Int(exactly: rounded) else { return nil }
        let code = money.currency?.code
        let currency = FareCurrency(
            currency: code,
            currencyCode: code,
            defaultFractionDigits: digits,
            symbol: nil
        )
        return FareMonetaryAmount(cents: cents, currency: currency)
    }
}