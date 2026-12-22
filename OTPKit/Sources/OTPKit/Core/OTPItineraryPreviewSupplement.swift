//
//  OTPItineraryPreviewSupplement.swift
//  OTPKit
//
//  Copyright © Open Transit Software Foundation
//  This source code is licensed under the Apache 2.0 license found in the
//  LICENSE file in the root directory of this source tree.
//

import SwiftUI

/// Host-provided supplementary content above the itinerary preview footer (before navigation starts).
public struct OTPItineraryPreviewSupplementContent {
    private let _makeView: (Itinerary) -> AnyView

    public init<V: View>(_ content: @escaping (Itinerary) -> V) {
        _makeView = { itinerary in AnyView(content(itinerary)) }
    }

    func makeView(for itinerary: Itinerary) -> AnyView {
        _makeView(itinerary)
    }
}

private struct OTPItineraryPreviewSupplementKey: EnvironmentKey {
    static let defaultValue: OTPItineraryPreviewSupplementContent? = nil
}

public extension EnvironmentValues {
    var otpItineraryPreviewSupplement: OTPItineraryPreviewSupplementContent? {
        get { self[OTPItineraryPreviewSupplementKey.self] }
        set { self[OTPItineraryPreviewSupplementKey.self] = newValue }
    }
}

/// Renders host-provided itinerary preview notices when configured.
struct OTPItineraryPreviewSupplementSlot: View {
    let itinerary: Itinerary

    @Environment(\.otpItineraryPreviewSupplement) private var supplement

    var body: some View {
        if let supplement {
            supplement.makeView(for: itinerary)
        }
    }
}