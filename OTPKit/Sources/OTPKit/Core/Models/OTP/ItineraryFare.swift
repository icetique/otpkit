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

/// OTP2 Fares v2 payload attached to a plan itinerary (`fare.legProducts` in REST `/plan`).
public struct ItineraryFare: Codable, Hashable, Sendable {
    /// Groups of products keyed to one or more leg indices on the parent itinerary (walk legs included in indices).
    public let legProducts: [FareLegProductGroup]

    public init(legProducts: [FareLegProductGroup]) {
        self.legProducts = legProducts
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        legProducts = Self.decodeLegProducts(from: container)
    }

    private enum CodingKeys: String, CodingKey {
        case legProducts
    }

    private static func decodeLegProducts(from container: KeyedDecodingContainer<CodingKeys>) -> [FareLegProductGroup] {
        guard let groups = try? container.decode([Lossy<FareLegProductGroup>].self, forKey: .legProducts) else {
            return []
        }
        return groups.compactMap(\.value)
    }
}

/// Associates fare products with itinerary leg indices from the OTP response.
public struct FareLegProductGroup: Codable, Hashable, Sendable {
    public let legIndices: [Int]
    public let products: [FareProduct]

    public init(legIndices: [Int], products: [FareProduct]) {
        self.legIndices = legIndices
        self.products = products
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        guard let indices = try? container.decode([Int].self, forKey: .legIndices) else {
            throw DecodingError.dataCorruptedError(
                forKey: .legIndices,
                in: container,
                debugDescription: "legIndices must be an array of integers"
            )
        }
        let decodedProducts = (try? container.decode([Lossy<FareProduct>].self, forKey: .products)) ?? []
        let products = decodedProducts.compactMap(\.value)
        legIndices = indices
        self.products = products
    }

    private enum CodingKeys: String, CodingKey {
        case legIndices
        case products
    }
}

/// A single purchasable fare product returned inside a leg product group.
public struct FareProduct: Codable, Hashable, Sendable {
    public let id: String?
    public let name: String?
    /// Absent when the planner did not provide a price; zero cents is a valid price when present.
    public let amount: FareMonetaryAmount?

    public init(id: String?, name: String?, amount: FareMonetaryAmount?) {
        self.id = id
        self.name = name
        self.amount = amount
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try? container.decode(String.self, forKey: .id)
        name = try? container.decode(String.self, forKey: .name)
        amount = try? container.decode(FareMonetaryAmount.self, forKey: .amount)
        guard id != nil || name != nil || amount != nil else {
            throw DecodingError.dataCorruptedError(
                forKey: .id,
                in: container,
                debugDescription: "Fare product must include id, name, or amount"
            )
        }
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case name
        case amount
    }
}

/// Money amount as returned by OTP (`amount.cents` plus nested currency object).
public struct FareMonetaryAmount: Codable, Hashable, Sendable {
    public let cents: Int
    public let currency: FareCurrency

    public init(cents: Int, currency: FareCurrency) {
        self.cents = cents
        self.currency = currency
    }
}

/// Currency metadata from OTP fare payloads.
public struct FareCurrency: Codable, Hashable, Sendable {
    public let currency: String?
    public let currencyCode: String?
    public let defaultFractionDigits: Int?
    public let symbol: String?

    public init(
        currency: String?,
        currencyCode: String?,
        defaultFractionDigits: Int?,
        symbol: String?
    ) {
        self.currency = currency
        self.currencyCode = currencyCode
        self.defaultFractionDigits = defaultFractionDigits
        self.symbol = symbol
    }
}

// MARK: - Lossy element decoding

private struct Lossy<Value: Decodable>: Decodable {
    let value: Value?

    init(from decoder: Decoder) throws {
        value = try? Value(from: decoder)
    }
}