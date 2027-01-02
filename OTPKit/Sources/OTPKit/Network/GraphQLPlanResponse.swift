/*
 * Copyright (C) Open Transit Software Foundation
 *
 * Licensed under the Apache License, Version 2.0 (the "License");
 * you may not use this file except in compliance with the License.
 * You may obtain a copy at:
 *
 *      http://www.apache.org/licenses/LICENSE-2.0
 *
 * Unless required by law or agreed to in writing, software
 * distributed under the License is distributed on an "AS IS" BASIS,
 * WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
 * See the License for specific language governing permissions and
 * limitations under the License.
 */

import Foundation
import OSLog

// Internal wire types for the OTP 2.x GTFS GraphQL API `plan` query, plus the
// mapping that converts them into the public models shared with the REST path.

/// The standard GraphQL response envelope, generic over the query's payload shape.
struct GraphQLEnvelope<Payload: Decodable>: Decodable {
    let data: Payload?
    let errors: [GraphQLErrorMessage]?
}

struct GraphQLErrorMessage: Decodable {
    let message: String
}

struct GraphQLPlanData: Decodable {
    let plan: GraphQLPlan?
}

struct GraphQLPlan: Decodable {
    let date: Date
    let from: GraphQLPlace
    let to: GraphQLPlace
    let routingErrors: [GraphQLRoutingError]
    let itineraries: [GraphQLItinerary]
}

struct GraphQLRoutingError: Decodable {
    let code: String
    let description: String
}

struct GraphQLItinerary: Decodable {
    let duration: Int
    let startTime: Date
    let endTime: Date
    let walkTime: Int
    let waitingTime: Int
    let walkDistance: Double?
    let elevationLost: Double?
    let elevationGained: Double?
    let numberOfTransfers: Int
    let legs: [GraphQLLeg]
}

struct GraphQLLeg: Decodable {
    let startTime: Date
    let endTime: Date
    let mode: String
    let route: GraphQLRoute?
    let from: GraphQLPlace
    let to: GraphQLPlace
    let legGeometry: GraphQLLegGeometry?
    let distance: Double
    let transitLeg: Bool?
    let rentedBike: Bool?
    let duration: Double
    let realTime: Bool?
    let departureDelay: Int?
    let arrivalDelay: Int?
    let headsign: String?
    let intermediatePlaces: [GraphQLPlace]?
    let steps: [GraphQLStep]?
    let trip: GraphQLTrip?
    /// OTP2 Fares v2 uses attached per leg; absent on older GraphQL deployments.
    let fareProducts: [LossyGraphQLFareProductUse]?

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        startTime = try container.decode(Date.self, forKey: .startTime)
        endTime = try container.decode(Date.self, forKey: .endTime)
        mode = try container.decode(String.self, forKey: .mode)
        route = try container.decodeIfPresent(GraphQLRoute.self, forKey: .route)
        from = try container.decode(GraphQLPlace.self, forKey: .from)
        to = try container.decode(GraphQLPlace.self, forKey: .to)
        legGeometry = try container.decodeIfPresent(GraphQLLegGeometry.self, forKey: .legGeometry)
        distance = try container.decode(Double.self, forKey: .distance)
        transitLeg = try container.decodeIfPresent(Bool.self, forKey: .transitLeg)
        rentedBike = try container.decodeIfPresent(Bool.self, forKey: .rentedBike)
        duration = try container.decode(Double.self, forKey: .duration)
        realTime = try container.decodeIfPresent(Bool.self, forKey: .realTime)
        departureDelay = try container.decodeIfPresent(Int.self, forKey: .departureDelay)
        arrivalDelay = try container.decodeIfPresent(Int.self, forKey: .arrivalDelay)
        headsign = try container.decodeIfPresent(String.self, forKey: .headsign)
        intermediatePlaces = try container.decodeIfPresent([GraphQLPlace].self, forKey: .intermediatePlaces)
        steps = try container.decodeIfPresent([GraphQLStep].self, forKey: .steps)
        trip = try container.decodeIfPresent(GraphQLTrip.self, forKey: .trip)
        fareProducts = try? container.decode([LossyGraphQLFareProductUse].self, forKey: .fareProducts)
    }

    private enum CodingKeys: String, CodingKey {
        case startTime, endTime, mode, route, from, to, legGeometry, distance, transitLeg, rentedBike
        case duration, realTime, departureDelay, arrivalDelay, headsign, intermediatePlaces, steps, trip
        case fareProducts
    }

    var decodedFareProducts: [GraphQLFareProductUse] {
        fareProducts?.compactMap(\.value) ?? []
    }
}

struct LossyGraphQLFareProductUse: Decodable {
    let value: GraphQLFareProductUse?

    init(from decoder: Decoder) throws {
        value = try? GraphQLFareProductUse(from: decoder)
    }
}

struct GraphQLRoute: Decodable {
    let gtfsId: String?
    let shortName: String?
    let longName: String?
    let type: Int?
    let color: String?
    let textColor: String?
    let agency: GraphQLAgency?
}

struct GraphQLTrip: Decodable {
    let gtfsId: String?
}

struct GraphQLAgency: Decodable {
    let name: String
    let gtfsId: String?
}

struct GraphQLPlace: Decodable {
    let name: String?
    let lon: Double
    let lat: Double
    let vertexType: String?
    let stop: GraphQLStop?
    let vehicleRentalStation: GraphQLVehicleRentalStationRef?
    let rentalVehicle: GraphQLRentalVehicleRef?
}

struct GraphQLStop: Decodable {
    let gtfsId: String?
    let code: String?
}

struct GraphQLVehicleRentalStationRef: Decodable {
    let stationId: String?
}

struct GraphQLRentalVehicleRef: Decodable {
    let vehicleId: String?
}

struct GraphQLLegGeometry: Decodable {
    let points: String?
    let length: Int?
}

struct GraphQLStep: Decodable {
    let distance: Double
    let streetName: String?
    let relativeDirection: String?
    let lon: Double
    let lat: Double
}

// MARK: - Mapping to public models

extension GraphQLPlan {
    func toPlan() -> Plan {
        Plan(
            date: date,
            from: from.toPlace(),
            to: to.toPlace(),
            itineraries: itineraries.map { $0.toItinerary() }
        )
    }

    /// Maps the first actionable routing error to the REST-style `ErrorResponse`, or nil
    /// when itineraries were found. `WALKING_BETTER_THAN_TRANSIT` is advisory, not a failure.
    func toErrorResponse() -> ErrorResponse? {
        guard
            itineraries.isEmpty,
            let routingError = routingErrors.first(where: { $0.code != "WALKING_BETTER_THAN_TRANSIT" })
        else {
            return nil
        }

        return routingError.toErrorResponse()
    }
}

extension GraphQLRoutingError {
    func toErrorResponse() -> ErrorResponse {
        let messageCode: ErrorResponseCode

        switch code {
        case "OUTSIDE_BOUNDS":
            messageCode = .outsideBounds
        case "NO_TRANSIT_CONNECTION", "NO_DIRECT_MODE_CONNECTION":
            messageCode = .pathNotFound
        case "NO_TRANSIT_CONNECTION_IN_SEARCH_WINDOW", "OUTSIDE_SERVICE_PERIOD":
            messageCode = .noTransitTimes
        case "LOCATION_NOT_FOUND", "NO_STOPS_IN_RANGE":
            messageCode = .locationNotAccessible
        default:
            Logger.main.warning("Unrecognized OTP routing error code: \(code)")
            messageCode = .unknown
        }

        // `id` is an OTP 1.x REST wire field with no GraphQL equivalent; consumers key off messageCode.
        return ErrorResponse(id: nil, message: description, messageCode: messageCode)
    }
}

extension GraphQLItinerary {
    func toItinerary() -> Itinerary {
        let mappedLegs = legs.map { $0.toLeg() }
        let fare = GraphQLItineraryFareBuilder.buildItineraryFare(legs: legs)

        return Itinerary(
            duration: duration,
            startTime: startTime,
            endTime: endTime,
            walkTime: walkTime,
            transitTime: max(0, duration - walkTime - waitingTime),
            waitingTime: waitingTime,
            walkDistance: walkDistance ?? 0,
            walkLimitExceeded: false,
            elevationLost: elevationLost ?? 0,
            elevationGained: elevationGained ?? 0,
            transfers: numberOfTransfers,
            legs: mappedLegs,
            fare: fare
        )
    }
}

extension GraphQLLeg {
    func toLeg() -> Leg {
        Leg(
            startTime: startTime,
            endTime: endTime,
            mode: mode,
            routeType: route?.type.flatMap { RouteType(rawValue: $0) },
            routeColor: route?.color,
            routeTextColor: route?.textColor,
            route: route?.shortName,
            routeId: route?.gtfsId,
            tripId: trip?.gtfsId,
            agencyName: route?.agency?.name,
            agencyId: route?.agency?.gtfsId,
            routeShortName: route?.shortName,
            routeLongName: route?.longName,
            from: from.toPlace(),
            to: to.toPlace(),
            legGeometry: LegGeometry(points: legGeometry?.points ?? "", length: legGeometry?.length ?? 0),
            distance: distance,
            transitLeg: transitLeg,
            duration: Int(duration.rounded()),
            realTime: realTime,
            streetNames: nil,
            pathway: nil,
            steps: steps?.map { $0.toStep() },
            headsign: headsign,
            intermediateStops: intermediatePlaces?.map { $0.toPlace() },
            departureDelay: departureDelay,
            arrivalDelay: arrivalDelay,
            rentedBike: rentedBike
        )
    }
}

extension GraphQLPlace {
    func toPlace() -> Place {
        Place(
            name: name ?? "",
            lon: lon,
            lat: lat,
            vertexType: vertexType ?? "NORMAL",
            stopId: stop?.gtfsId,
            stopCode: stop?.code,
            bikeShareId: vehicleRentalStation?.stationId ?? rentalVehicle?.vehicleId
        )
    }
}

extension GraphQLStep {
    func toStep() -> Step {
        Step(
            distance: distance,
            streetName: streetName ?? "",
            relativeDirection: relativeDirection,
            elevationChange: nil,
            lon: lon,
            lat: lat
        )
    }
}
