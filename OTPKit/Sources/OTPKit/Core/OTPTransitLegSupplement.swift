//
//  OTPTransitLegSupplement.swift
//  OTPKit
//
//  Copyright © Open Transit Software Foundation
//  This source code is licensed under the Apache 2.0 license found in the
//  LICENSE file in the root directory of this source tree.
//

import SwiftUI

/// Host-provided supplementary notice for a transit leg in the directions rail.
public struct OTPTransitLegSupplementContent: @unchecked Sendable {
    private let _makeView: @MainActor (Leg) -> AnyView

    public init<V: View>(@MainActor @ViewBuilder _ content: @escaping (Leg) -> V) {
        _makeView = { @MainActor leg in AnyView(content(leg)) }
    }

    @MainActor
    func makeView(for leg: Leg) -> AnyView {
        _makeView(leg)
    }
}

private struct OTPTransitLegSupplementKey: EnvironmentKey {
    static let defaultValue: OTPTransitLegSupplementContent? = nil
}

public extension EnvironmentValues {
    var otpTransitLegSupplement: OTPTransitLegSupplementContent? {
        get { self[OTPTransitLegSupplementKey.self] }
        set { self[OTPTransitLegSupplementKey.self] = newValue }
    }
}

/// Renders the host notice below a transit leg when configured.
struct OTPTransitLegSupplementSlot: View {
    let leg: Leg

    @Environment(\.otpTransitLegSupplement) private var supplement

    var body: some View {
        if leg.transitLeg == true, let supplement {
            supplement.makeView(for: leg)
        }
    }
}