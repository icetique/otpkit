//
//  OTPScheduleTimeZoneTests.swift
//  OTPKitTests
//

import CoreLocation
import Foundation
import Testing
@testable import OTPKit

@Suite("OTP schedule time zone")
struct OTPScheduleTimeZoneTests {
    private let serviceZone = TimeZone(identifier: "Asia/Nicosia")!

    private func wallTime(year: Int, month: Int, day: Int, hour: Int, minute: Int) -> Date {
        var components = DateComponents()
        components.calendar = Calendar.otpGregorian(in: serviceZone)
        components.timeZone = serviceZone
        components.year = year
        components.month = month
        components.day = day
        components.hour = hour
        components.minute = minute
        return components.date!
    }

    @Test("Wire date and time use the configured schedule zone")
    func wireSerializationUsesScheduleZone() {
        let instant = wallTime(year: 2026, month: 12, day: 22, hour: 9, minute: 0)
        let request = TripPlanRequest(
            origin: CLLocationCoordinate2D(latitude: 35.151, longitude: 33.368),
            destination: CLLocationCoordinate2D(latitude: 35.168, longitude: 33.361),
            date: instant,
            time: instant
        )
        let wire = OTPTripTimeFormatting.wireDateAndTime(for: request, in: serviceZone)
        #expect(wire.date == "12-22-2026")
        #expect(wire.time == "9:00 AM")
    }

    @Test("Device-zone wire format is unchanged when schedule zone is unset")
    func deviceZoneDefaultMatchesLegacyFormatters() {
        NSTimeZone.default = NSTimeZone(timeZoneWithName: "America/Los_Angeles") ?? .system
        defer { NSTimeZone.resetSystemTimeZone() }

        let instant = Date(timeIntervalSince1970: 1_766_400_000)
        let legacyDate = instant.formattedTripDate
        let legacyTime = instant.formattedTripTime

        let request = TripPlanRequest(
            origin: CLLocationCoordinate2D(latitude: 0, longitude: 0),
            destination: CLLocationCoordinate2D(latitude: 1, longitude: 1),
            date: instant,
            time: instant
        )
        let wire = OTPTripTimeFormatting.wireDateAndTime(for: request, in: .autoupdatingCurrent)
        #expect(wire.date == legacyDate)
        #expect(wire.time == legacyTime)
    }
}