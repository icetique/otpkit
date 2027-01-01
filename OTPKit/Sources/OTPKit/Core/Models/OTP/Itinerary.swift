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
import MapKit
import OSLog

/// Represents a travel itinerary with detailed segments and timings.
public struct Itinerary: Codable, Hashable {
    /// Total duration of the itinerary in seconds.
    public let duration: Int

    /// Start time of the itinerary.
    public let startTime: Date

    /// End time of the itinerary.
    public let endTime: Date

    /// Total walking time in seconds within the itinerary.
    public let walkTime: Int

    /// Total transit time in seconds within the itinerary.
    public let transitTime: Int

    /// Total waiting time in seconds within the itinerary.
    public let waitingTime: Int

    /// Total walking distance in meters within the itinerary.
    public let walkDistance: Double

    /// Indicates whether the walking distance limit was exceeded.
    public let walkLimitExceeded: Bool

    /// Total elevation lost in meters within the itinerary.
    public let elevationLost: Double

    /// Total elevation gained in meters within the itinerary.
    public let elevationGained: Double

    /// Number of transfers within the itinerary.
    public let transfers: Int

    /// Array of `Leg` objects representing individual segments of the itinerary.
    public let legs: [Leg]

    /// OTP2 fare products for this itinerary, when the planner supplied `fare.legProducts`.
    public let fare: ItineraryFare?

    public init(
        duration: Int,
        startTime: Date,
        endTime: Date,
        walkTime: Int,
        transitTime: Int,
        waitingTime: Int,
        walkDistance: Double,
        walkLimitExceeded: Bool,
        elevationLost: Double,
        elevationGained: Double,
        transfers: Int,
        legs: [Leg],
        fare: ItineraryFare? = nil
    ) {
        self.duration = duration
        self.startTime = startTime
        self.endTime = endTime
        self.walkTime = walkTime
        self.transitTime = transitTime
        self.waitingTime = waitingTime
        self.walkDistance = walkDistance
        self.walkLimitExceeded = walkLimitExceeded
        self.elevationLost = elevationLost
        self.elevationGained = elevationGained
        self.transfers = transfers
        self.legs = legs
        self.fare = fare
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        duration = try container.decode(Int.self, forKey: .duration)
        startTime = try container.decode(Date.self, forKey: .startTime)
        endTime = try container.decode(Date.self, forKey: .endTime)
        walkTime = try container.decode(Int.self, forKey: .walkTime)
        transitTime = try container.decode(Int.self, forKey: .transitTime)
        waitingTime = try container.decode(Int.self, forKey: .waitingTime)
        walkDistance = try container.decode(Double.self, forKey: .walkDistance)
        walkLimitExceeded = try container.decode(Bool.self, forKey: .walkLimitExceeded)
        elevationLost = try container.decode(Double.self, forKey: .elevationLost)
        elevationGained = try container.decode(Double.self, forKey: .elevationGained)
        transfers = try container.decode(Int.self, forKey: .transfers)
        legs = try container.decode([Leg].self, forKey: .legs)
        fare = try? container.decode(ItineraryFare.self, forKey: .fare)
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(duration, forKey: .duration)
        try container.encode(startTime, forKey: .startTime)
        try container.encode(endTime, forKey: .endTime)
        try container.encode(walkTime, forKey: .walkTime)
        try container.encode(transitTime, forKey: .transitTime)
        try container.encode(waitingTime, forKey: .waitingTime)
        try container.encode(walkDistance, forKey: .walkDistance)
        try container.encode(walkLimitExceeded, forKey: .walkLimitExceeded)
        try container.encode(elevationLost, forKey: .elevationLost)
        try container.encode(elevationGained, forKey: .elevationGained)
        try container.encode(transfers, forKey: .transfers)
        try container.encode(legs, forKey: .legs)
        try container.encodeIfPresent(fare, forKey: .fare)
    }

    private enum CodingKeys: String, CodingKey {
        case duration
        case startTime
        case endTime
        case walkTime
        case transitTime
        case waitingTime
        case walkDistance
        case walkLimitExceeded
        case elevationLost
        case elevationGained
        case transfers
        case legs
        case fare
    }

    /// Array of `Leg` objects with walk less than 1 minute in duration removed
    /// and consecutive legs with the same route merged.
    public var relevantLegs: [Leg] {
        // First, filter out short walks
        let filteredLegs = legs.filter { leg in
            if leg.walkMode {
                return leg.duration > 60
            } else {
                return true
            }
        }

        // Then, merge consecutive legs with the same route
        var mergedLegs: [Leg] = []
        var currentLeg: Leg?

        for leg in filteredLegs {
            guard let current = currentLeg else {
                currentLeg = leg
                continue
            }

            if Leg.shouldMergeLegs(leg1: current, leg2: leg) {
                // Merge by creating a new leg with combined properties
                currentLeg = Leg.mergeLegs(leg1: current, leg2: leg)
            } else {
                // Add the current leg to results and start a new one
                mergedLegs.append(current)
                currentLeg = leg
            }
        }

        // Don't forget to add the last leg
        if let last = currentLeg {
            mergedLegs.append(last)
        }

        return mergedLegs
    }

    public var summary: String {
        let time = Formatters.formatDateToTime(startTime)
        let formattedDuration = Formatters.formatTimeDuration(duration)
        return OTPLoc("itinerary.summary",
                      comment: "Summary of an itinerary: departure time, then duration",
                      time, formattedDuration)
    }

    /// Calculates a bounding box for the coordinates represented by this Itinerary's `Leg`s.
    public var boundingBox: MKMapRect? {
        let coordinates = legs.flatMap { leg in
            leg.decodePolyline() ?? []
        }

        guard let firstCoordinate = coordinates.first else {
            Logger.main.warning("boundingBox: No coordinates found, returning nil")
            return nil
        }

        // Initialize with first coordinate to avoid infinity issues
        var minPoint = MKMapPoint(firstCoordinate)
        var maxPoint = minPoint

        // Find the bounding box by comparing all map points
        for coordinate in coordinates.dropFirst() {
            let point = MKMapPoint(coordinate)
            minPoint.x = min(minPoint.x, point.x)
            minPoint.y = min(minPoint.y, point.y)
            maxPoint.x = max(maxPoint.x, point.x)
            maxPoint.y = max(maxPoint.y, point.y)
        }

        return MKMapRect(
            origin: minPoint,
            size: MKMapSize(width: maxPoint.x - minPoint.x, height: maxPoint.y - minPoint.y)
        )
    }
}
