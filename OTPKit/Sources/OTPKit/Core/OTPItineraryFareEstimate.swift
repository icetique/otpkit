//
//  OTPItineraryFareEstimate.swift
//  OTPKit
//
//  Copyright © Open Transit Software Foundation
//  This source code is licensed under the Apache 2.0 license found in the
//  LICENSE file in the root directory of this source tree.
//

import SwiftUI

/// Host-provided estimated fare labels for trip results and itinerary preview.
public struct OTPItineraryFareEstimateContent {
    private let _tripTotal: (Itinerary) -> String?
    private let _tripTotalAccessibility: (Itinerary) -> String?
    private let _legFare: (Itinerary, Int, Leg) -> String?
    private let _legFareAccessibility: (Itinerary, Int, Leg) -> String?

    public init(
        tripTotal: @escaping (Itinerary) -> String?,
        tripTotalAccessibility: @escaping (Itinerary) -> String? = { _ in nil },
        legFare: @escaping (Itinerary, Int, Leg) -> String?,
        legFareAccessibility: @escaping (Itinerary, Int, Leg) -> String? = { _, _, _ in nil }
    ) {
        _tripTotal = tripTotal
        _tripTotalAccessibility = tripTotalAccessibility
        _legFare = legFare
        _legFareAccessibility = legFareAccessibility
    }

    func tripTotal(for itinerary: Itinerary) -> String? {
        _tripTotal(itinerary)
    }

    func tripTotalAccessibility(for itinerary: Itinerary) -> String? {
        _tripTotalAccessibility(itinerary)
    }

    func legFare(itinerary: Itinerary, legIndex: Int, leg: Leg) -> String? {
        _legFare(itinerary, legIndex, leg)
    }

    func legFareAccessibility(itinerary: Itinerary, legIndex: Int, leg: Leg) -> String? {
        _legFareAccessibility(itinerary, legIndex, leg)
    }
}

private struct OTPItineraryFareEstimateKey: EnvironmentKey {
    static let defaultValue: OTPItineraryFareEstimateContent? = nil
}

public extension EnvironmentValues {
    var otpItineraryFareEstimate: OTPItineraryFareEstimateContent? {
        get { self[OTPItineraryFareEstimateKey.self] }
        set { self[OTPItineraryFareEstimateKey.self] = newValue }
    }
}

/// Compact estimated-fare chip matching host step-list styling.
struct FareEstimateChipView: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.caption.weight(.bold))
            .foregroundStyle(Color(red: 0.36, green: 0.36, blue: 0.36))
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(Color(red: 0.91, green: 0.91, blue: 0.91))
            .clipShape(RoundedRectangle(cornerRadius: 6))
    }
}