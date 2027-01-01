//
//  DirectionLegVehicleView.swift
//  OTPKit
//
//  Created by Hilmy Veradin on 08/08/24.
//

import SwiftUI

struct DirectionLegVehicleView: View {
    let leg: Leg
    var fareChipText: String?
    var fareChipAccessibilityLabel: String?
    @State private var showIntermediateStops = false

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                // Boarding section
                DirectionLegContainerView {
                    // Route number badge
                    Text(leg.route ?? "")
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(backgroundColor)
                        .foregroundStyle(.white)
                        .font(.caption)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                } rightContent: {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(boardingText)
                                .font(.headline)
                            if let fareChipText {
                                FareEstimateChipView(text: fareChipText)
                                    .accessibilityLabel(fareChipAccessibilityLabel ?? fareChipText)
                            }
                        }

                        Text(leg.headsign ?? "")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack {
                            // The boarding stop, not `leg.to` — that is where the rider gets off,
                            // and it is shown in the alighting section below.
                            if let stopCode = leg.from.stopCode {
                                Text(OTPLoc("leg.stop_id", comment: "Transit stop identifier", stopCode))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Text(OTPLoc("leg.scheduled_at", comment: "Scheduled departure time for a transit leg",
                                        Formatters.formatDateToTime(leg.startTime)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .padding(.bottom, 4)

                if let intermediateStops = leg.intermediateStops, !intermediateStops.isEmpty {
                    intermediateStopsSection(stops: intermediateStops)
                        .padding(.bottom, 4)
                }

                // Alighting section
                DirectionLegContainerView {
                    // Empty space to align with the route badge
                    Color.clear
                } rightContent: {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(OTPLoc("leg.deboard_at", comment: "Label for where the rider exits the vehicle"))
                            .font(.headline)

                        Text(leg.to.name)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)

                        HStack {
                            if let stopCode = leg.to.stopCode {
                                Text(OTPLoc("leg.stop_id", comment: "Transit stop identifier", stopCode))
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            Text(OTPLoc("leg.arrives_at", comment: "Arrival time for a transit leg",
                                        Formatters.formatDateToTime(leg.endTime)))
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
            Spacer()
        }
    }

    private var backgroundColor: Color {
        if leg.mode == "TRAM" {
            Color.blue
        } else if leg.mode == "BUS" {
            Color.green
        } else {
            Color.pink
        }
    }

    @ViewBuilder
    private func intermediateStopsSection(stops: [Place]) -> some View {
        HStack(alignment: .top, spacing: 8) {
            Button(action: { showIntermediateStops.toggle() }, label: {
                Image(systemName: showIntermediateStops ? "chevron.down.circle.fill" : "chevron.right.circle.fill")
                    .font(.system(size: 20))
                    .foregroundColor(.blue)
            })
            .buttonStyle(.plain)
            .accessibilityLabel(
                OTPLoc(
                    "leg.intermediate_stops.toggle",
                    comment: "Accessibility label for expanding the list of intermediate transit stops on a leg"
                )
            )

            VStack(alignment: .leading, spacing: 6) {
                Text(
                    OTPLoc(
                        "leg.intermediate_stops.summary",
                        comment: "Summary above intermediate transit stops on a leg; argument is the stop count",
                        stops.count
                    )
                )
                .font(.subheadline.weight(.semibold))

                if showIntermediateStops {
                    VStack(alignment: .leading, spacing: 7) {
                        ForEach(Array(stops.enumerated()), id: \.offset) { _, stop in
                            Text(stop.name)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.leading, 12)
                    .overlay(alignment: .leading) {
                        Rectangle()
                            .fill((leg.routeUIColor ?? Color(.systemGray3)).opacity(0.4))
                            .frame(width: 2)
                    }
                }
            }
        }
    }

    private var boardingText: String {
        let agency = leg.agencyName ?? ""
        guard let route = leg.route, !route.isEmpty else {
            return OTPLoc("leg.board_agency_only", comment: "Board a vehicle when no route is known: agency", agency)
        }
        return OTPLoc("leg.board_with_route",
                      comment: "Board a vehicle: agency name, then route identifier",
                      agency, route)
    }
}

#Preview {
    DirectionLegVehicleView(leg: PreviewHelpers.buildLeg())
}
