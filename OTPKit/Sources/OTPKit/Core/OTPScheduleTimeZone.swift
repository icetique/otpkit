//
//  OTPScheduleTimeZone.swift
//  OTPKit
//

import Foundation

extension OTPConfiguration {
    /// Time zone used for trip-planning date/time pickers, OTP wire parameters, and itinerary clock display.
    /// When `nil`, OTPKit follows the device time zone.
    public var effectiveScheduleTimeZone: TimeZone {
        scheduleTimeZone ?? .autoupdatingCurrent
    }

    /// Whether the time picker should show an explicit schedule-time label (host-provided).
    public var showsScheduleTimeZoneLabel: Bool {
        guard scheduleTimeZone != nil, let label = scheduleTimeZoneLabel, !label.isEmpty else {
            return false
        }
        return scheduleTimeZone?.identifier != TimeZone.autoupdatingCurrent.identifier
    }
}

extension Calendar {
    public static func otpGregorian(in timeZone: TimeZone) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar
    }
}

public enum OTPTripTimeFormatting {
    private static let lock = NSLock()
    private static var cachedFormatters: [String: (date: DateFormatter, time12: DateFormatter, time24: DateFormatter)] = [:]

  private static func formatters(for timeZone: TimeZone) -> (date: DateFormatter, time12: DateFormatter, time24: DateFormatter) {
        lock.lock()
        defer { lock.unlock() }
        let key = timeZone.identifier
        if let existing = cachedFormatters[key] {
            return existing
        }

        func make(_ dateFormat: String, extras: ((DateFormatter) -> Void)? = nil) -> DateFormatter {
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.timeZone = timeZone
            formatter.dateFormat = dateFormat
            extras?(formatter)
            return formatter
        }

        let time12 = make("h:mm a") { formatter in
            formatter.amSymbol = "AM"
            formatter.pmSymbol = "PM"
        }
        let built = (make("MM-dd-yyyy"), time12, make("HH:mm"))
        cachedFormatters[key] = built
        return built
    }

    public static func tripDateString(for date: Date, in timeZone: TimeZone) -> String {
        formatters(for: timeZone).date.string(from: date)
    }

    public static func tripTimeString(for date: Date, in timeZone: TimeZone, use24Hour: Bool = false) -> String {
        if use24Hour {
            return formatters(for: timeZone).time24.string(from: date)
        }
        return formatters(for: timeZone).time12.string(from: date)
    }

    /// Combines the calendar day from `date` and clock from `time` in `timeZone`.
    public static func combineTripDateAndTime(date: Date, time: Date, in timeZone: TimeZone) -> Date? {
        let calendar = Calendar.otpGregorian(in: timeZone)
        let day = calendar.dateComponents([.year, .month, .day], from: date)
        let clock = calendar.dateComponents([.hour, .minute, .second], from: time)
        var merged = DateComponents()
        merged.year = day.year
        merged.month = day.month
        merged.day = day.day
        merged.hour = clock.hour
        merged.minute = clock.minute
        merged.second = clock.second
        return calendar.date(from: merged)
    }

    public static func wireDateAndTime(for request: TripPlanRequest, in timeZone: TimeZone) -> (date: String, time: String) {
        let subject = combineTripDateAndTime(date: request.date, time: request.time, in: timeZone) ?? request.date
        return (
            tripDateString(for: subject, in: timeZone),
            tripTimeString(for: subject, in: timeZone)
        )
    }
}