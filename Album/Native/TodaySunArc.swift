import SwiftUI
import UIKit

struct TodaySunArc: View {
    let stops: [PlanStop]
    let liveMinute: Int
    let liveDay: TripDay?
    let solarTimes: TripSolarTimes?
    @Binding var presentation: TodayPresentation
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.accessibilityDifferentiateWithoutColor) private var differentiateWithoutColor
    @Environment(\.tageslichtPalette) private var palette
    @State private var choosingTime = false
    @State private var lastHapticStop: String?
    @State private var draftDate = Date()
    @State private var lastPreviewUpdate = Date.distantPast

    private let startMinute = 6 * 60
    private let endMinute = 23 * 60
    private var minute: Int { presentation.displayedMinute(liveMinute: liveMinute) }
    private var timeLabel: String { String(format: "%02d:%02d", minute / 60, minute % 60) }
    private var focusStop: PlanStop? { stops.first { $0.id == presentation.focusStopID } }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(timeLabel).font(.system(.largeTitle, design: .rounded).weight(.bold).monospacedDigit())
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(presentation.isPreviewing ? "Vorschau" : phaseLabel)
                        .font(.subheadline.weight(.semibold))
                    Text(focusStop?.place.title ?? (stops.isEmpty ? "Tagesende" : "Tagesende"))
                        .font(.footnote.weight(.medium)).lineLimit(1)
                }
                Spacer(minLength: 4)
                Menu {
                    ForEach(stops) { stop in
                        Button {
                            let target = stop.arrivalMinute ?? minute
                            setPreview(target)
                        } label: {
                            if stop.id == focusStop?.id { Label(stop.place.title, systemImage: "checkmark") }
                            else { Text(stop.place.title) }
                        }
                    }
                } label: {
                    Image(systemName: "mappin.and.ellipse")
                        .frame(width: 44, height: 44)
                        .background(.ultraThinMaterial, in: Circle())
                }
                .disabled(stops.isEmpty)
                .accessibilityLabel("Stopps auswählen")
            }

            GeometryReader { proxy in
                let width = max(1, proxy.size.width)
                let height = max(75, proxy.size.height)
                let radius = width / 2 - 22
                let center = CGPoint(x: width / 2, y: height - 12)
                let progress = CGFloat(min(1, max(0, Double(minute - startMinute) / Double(endMinute - startMinute))))
                let angle = .pi * (1 - progress)
                let marker = CGPoint(x: center.x + radius * cos(angle), y: center.y - radius * sin(angle))
                ZStack {
                    Path { path in
                        path.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: true)
                    }
                    .stroke(palette.outline.color.opacity(0.35), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 7]))
                    Path { path in
                        path.move(to: center)
                        path.addArc(center: center, radius: radius, startAngle: .degrees(180), endAngle: .degrees(180 - Double(progress) * 180), clockwise: true)
                    }
                    .stroke(palette.accentColor, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                    ForEach(Array(stops.enumerated()), id: \.element.id) { index, stop in
                        if let arrival = stop.arrivalMinute, (startMinute...endMinute).contains(arrival) {
                            let position = CGFloat(Double(arrival - startMinute) / Double(endMinute - startMinute))
                            let tickAngle = .pi * (1 - position)
                            stopMarker(index: index, center: center, radius: radius, angle: tickAngle)
                        }
                    }
                    Circle().fill(palette.sunColor).frame(width: 24, height: 24)
                        .overlay(Circle().strokeBorder(.white.opacity(0.9), lineWidth: 2))
                        .shadow(color: palette.sunColor.opacity(0.55), radius: 12)
                        .position(marker)
                        .accessibilityHidden(true)
                    HStack {
                        Text("06:00")
                        Spacer()
                        Text("23:00")
                    }
                    .font(.caption2.weight(.medium).monospacedDigit())
                    .foregroundStyle(palette.secondaryInkColor)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0).onChanged { value in
                    let dx = min(radius, max(-radius, value.location.x - center.x))
                    let angleFromLeft = acos(min(1, max(-1, -dx / radius)))
                    let progress = 1 - angleFromLeft / .pi
                    let next = startMinute + Int((progress * CGFloat(endMinute - startMinute)).rounded())
                    let now = Date()
                    guard now.timeIntervalSince(lastPreviewUpdate) >= TageslichtMetrics.previewUpdateInterval else { return }
                    lastPreviewUpdate = now
                    setPreview(next)
                }.onEnded { _ in
                    let snapped = presentation.snap(minute: minute, stops: stops, previousStopID: lastHapticStop)
                    if let snapped, snapped != lastHapticStop { haptic() }
                    lastHapticStop = snapped
                })
                .accessibilityElement()
                .accessibilityLabel("Tageszeit")
                .accessibilityValue("\(timeLabel), \(focusStop?.place.title ?? "Tagesende")")
                .accessibilityHint("Mit vertikalem Wischen in 15-Minuten-Schritten ändern")
                .accessibilityAdjustableAction { direction in
                    switch direction {
                    case .increment: setPreview(minute + 15)
                    case .decrement: setPreview(minute - 15)
                    @unknown default: break
                    }
                }
            }
            .frame(height: 126)

            HStack(spacing: 10) {
                Button("Zeit wählen", systemImage: "clock") { prepareTimePicker(); choosingTime = true }
                    .buttonStyle(.bordered).tint(palette.inkColor)
                    if presentation.isPreviewing {
                        Button("Jetzt", systemImage: "arrow.uturn.backward") { resetNow() }
                            .buttonStyle(.borderedProminent).tint(palette.accentColor)
                            .accessibilityIdentifier("today-now")
                    }
                Spacer(minLength: 0)
                if let sunrise = solarTimes?.sunriseMinute, let sunset = solarTimes?.sunsetMinute {
                    Text("↑ \(String(format: "%02d:%02d", sunrise / 60, sunrise % 60)) · ↓ \(String(format: "%02d:%02d", sunset / 60, sunset % 60))")
                        .font(.caption2.monospacedDigit()).foregroundStyle(palette.secondaryInkColor)
                }
            }
            if palette.appearance != .automatic {
                Text("Darstellung fest: \(palette.darkness == 0 ? "Hell" : "Dunkel")")
                    .font(.caption.weight(.medium)).foregroundStyle(palette.secondaryInkColor)
            }
        }
        .padding(TageslichtMetrics.cardInset)
        .background {
            if reduceTransparency {
                RoundedRectangle(cornerRadius: TageslichtMetrics.cardRadius, style: .continuous).fill(palette.cardColor)
            } else {
                RoundedRectangle(cornerRadius: TageslichtMetrics.cardRadius, style: .continuous).fill(.regularMaterial)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: TageslichtMetrics.cardRadius).strokeBorder(palette.outline.color.opacity(0.22), lineWidth: 1))
        .sheet(isPresented: $choosingTime) { timePicker }
    }

    private var phaseLabel: String {
        switch minute { case ..<420: "Vor Sonnenaufgang"; case ..<720: "Vormittag"; case ..<1020: "Nachmittag"; case ..<1200: "Abend"; default: "Nacht" }
    }

    private func stopMarker(index: Int, center: CGPoint, radius: CGFloat, angle: CGFloat) -> some View {
        let x = center.x + radius * cos(angle)
        let y = center.y - radius * sin(angle)
        return Circle().fill(palette.cardColor).frame(width: 25, height: 25)
            .overlay(Circle().strokeBorder(palette.outline.color.opacity(0.55), lineWidth: 1))
            .overlay(Text(String(index + 1)).font(.caption2.weight(.bold)).foregroundStyle(palette.inkColor))
            .position(x: x, y: y)
            .accessibilityHidden(true)
    }

    private var timePicker: some View {
        NavigationStack {
            Form {
                DatePicker("Uhrzeit", selection: $draftDate, displayedComponents: .hourAndMinute)
                    .datePickerStyle(.wheel)
                    .accessibilityIdentifier("today-time-picker")
                Section("Stopps") {
                    ForEach(stops) { stop in
                        Button {
                            setPreview(stop.arrivalMinute ?? minute)
                            choosingTime = false
                        } label: {
                            HStack {
                                Text(stop.place.title)
                                Spacer()
                                if let arrival = stop.arrivalMinute { Text(String(format: "%02d:%02d", arrival / 60, arrival % 60)).monospacedDigit() }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Zeit wählen")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Abbrechen") { choosingTime = false } }
                ToolbarItem(placement: .confirmationAction) { Button("Fertig") { setPreview(Calendar.current.component(.hour, from: draftDate) * 60 + Calendar.current.component(.minute, from: draftDate)); choosingTime = false } }
            }
        }
        .presentationDetents([.medium, .large])
    }

    private func prepareTimePicker() {
        var components = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        components.hour = minute / 60; components.minute = minute % 60
        draftDate = Calendar.current.date(from: components) ?? Date()
    }
    private func setPreview(_ value: Int) {
        presentation.preview(minute: value, stops: stops, liveDay: liveDay)
        let snapped = presentation.snap(minute: min(endMinute, max(startMinute, value)), stops: stops, previousStopID: lastHapticStop)
        if let snapped, snapped != lastHapticStop { haptic() }
        lastHapticStop = snapped
    }
    private func resetNow() {
        withTransaction(Transaction(animation: reduceMotion ? nil : .easeInOut(duration: 0.35))) {
            presentation.reset(stops: stops, liveMinute: liveMinute, liveDay: liveDay)
        }
        lastHapticStop = presentation.focusStopID
    }
    private func haptic() { UISelectionFeedbackGenerator().selectionChanged() }
}
