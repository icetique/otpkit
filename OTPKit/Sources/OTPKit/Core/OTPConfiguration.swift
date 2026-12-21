//
//  OTPConfiguration.swift
//  OTPKit
//
//  Created by Manu on 2025-07-05.
//

import MapKit
import SwiftUI

/// Core configuration for OTPKit including server URL, transport modes, and UI theme.
/// The map provider must be supplied separately as OTPKit no longer hosts its own map view.
public struct OTPConfiguration {
    /// The OpenTripPlanner server API endpoint URL
    public let otpServerURL: URL

    /// Available transport modes for trip planning
    public let enabledTransportModes: [TransportMode]

    /// UI theme configuration
    public let themeConfiguration: OTPThemeConfiguration

    /// Geographic region for location search suggestions.
    /// Search results will be strictly limited to this region.
    public let searchRegion: MKCoordinateRegion

    /// Optional service-area time zone for trip-planning pickers, OTP requests, and clock display.
    /// When `nil`, OTPKit uses the device time zone (existing behavior).
    public let scheduleTimeZone: TimeZone?

    /// Short label shown beside the date/time picker when `scheduleTimeZone` differs from the device zone
    /// (for example "Cyprus time").
    public let scheduleTimeZoneLabel: String?

    /// When true, trip options include a persisted "Minimize Transfers" toggle that adds
    /// `transferPenalty` on OTP 1.x REST `/plan` requests.
    public let showsMinimizeTransfersOption: Bool

    public init(
        otpServerURL: URL,
        // An explicit list, not `allCases`: new framework modes (like .bikeRental, which
        // needs backend rental support) must be opted into by hosts, never inherited.
        enabledTransportModes: [TransportMode] = [.transit, .walk, .bike, .car],
        themeConfiguration: OTPThemeConfiguration = OTPThemeConfiguration(),
        searchRegion: MKCoordinateRegion,
        scheduleTimeZone: TimeZone? = nil,
        scheduleTimeZoneLabel: String? = nil,
        showsMinimizeTransfersOption: Bool = false
    ) {
        self.otpServerURL = otpServerURL
        self.enabledTransportModes = enabledTransportModes
        self.themeConfiguration = themeConfiguration
        self.searchRegion = searchRegion
        self.scheduleTimeZone = scheduleTimeZone
        self.scheduleTimeZoneLabel = scheduleTimeZoneLabel
        self.showsMinimizeTransfersOption = showsMinimizeTransfersOption
    }
}

// MARK: - Environment Key for Search Region

private struct OTPSearchRegionKey: EnvironmentKey {
    // Default to Seattle area for previews (matches existing PreviewHelpers coordinates)
    static let defaultValue = MKCoordinateRegion(
        center: CLLocationCoordinate2D(latitude: 47.6062, longitude: -122.3321),
        latitudinalMeters: 50000,
        longitudinalMeters: 50000
    )
}

extension EnvironmentValues {
    public var otpSearchRegion: MKCoordinateRegion {
        get { self[OTPSearchRegionKey.self] }
        set { self[OTPSearchRegionKey.self] = newValue }
    }
}
