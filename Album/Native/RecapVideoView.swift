import AVKit
import SwiftUI
import UIKit

/// Einstieg auf der letzten Seite des Rückblicks.
struct RecapVideoButton: View {
    @State private var presented = false

    var body: some View {
        Button { presented = true } label: {
            Label("Als Video teilen", systemImage: "film")
                .frame(maxWidth: .infinity, minHeight: Stitch.Size.touch)
                .contentShape(Rectangle())
        }
        .accessibilityIdentifier("recap-video")
        .sheet(isPresented: $presented) { RecapVideoSheet() }
    }
}

private struct RecapVideoSheet: View {
    private enum Phase: Equatable { case ready, rendering, done(URL), failed }

    @Environment(AlbumStore.self) private var store
    @Environment(\.dismiss) private var dismiss
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase = Phase.ready
    @State private var plan: RecapVideoPlan?
    @State private var photoCount: Int?
    @State private var progress = 0.0
    @State private var work: Task<Void, Never>?
    @State private var player: AVPlayer?
    @State private var sharing = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Stitch.Space.m) {
                content
            }
            .frame(maxWidth: 680, alignment: .leading)
            .frame(maxWidth: .infinity)
            .padding(Stitch.Space.page)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) { actions }
        .foregroundStyle(Stitch.ink)
        .background(PaperBackground())
        .presentationDragIndicator(.visible)
        .onAppear(perform: prepare)
        .onDisappear {
            work?.cancel()
            player?.pause()
        }
        .sheet(isPresented: $sharing) {
            if case .done(let url) = phase { RecapVideoShareSheet(url: url) }
        }
    }

    private var tooFew: Bool { photoCount != nil && plan == nil }

    @ViewBuilder private var content: some View {
        Text(tooFew ? "Noch zu wenig Fotos" : "Rückblick als Video")
            .font(Stitch.Face.title())
            .accessibilityAddTraits(.isHeader)
        if tooFew, let photoCount {
            note("Für das Video braucht ihr mindestens \(RecapVideoPlan.minimumPhotos) eigene Fotos. Zurzeit \(photoCount == 1 ? "ist es 1 Foto" : "sind es \(photoCount) Fotos"). Füge im Album unter „Kamera und Fotos“ weitere hinzu.")
        } else {
            switch phase {
            case .ready:
                note("Etwa 15 Sekunden im Hochformat, ohne Ton. Zu sehen sind die Stadt, ausgewählte Fotos und Ortsnamen. Das Video entsteht nur auf diesem iPhone.")
            case .rendering:
                note("Das Video wird erstellt. Lass Album solange geöffnet.")
                ProgressView(value: progress)
                    .tint(Stitch.action)
                    .accessibilityLabel("Fortschritt")
                    .accessibilityIdentifier("recap-video-progress")
                Text("\(Int(progress * 100)) %")
                    .font(Stitch.Face.ticket)
                    .accessibilityHidden(true)
            case .done:
                note("Dein Video ist fertig. Schau es dir vor dem Teilen an.")
                if let player {
                    VideoPlayer(player: player)
                        .aspectRatio(9.0 / 16.0, contentMode: .fit)
                        .frame(maxHeight: 420)
                        .frame(maxWidth: .infinity)
                        .accessibilityLabel("Vorschau des Videos")
                }
            case .failed:
                note("Das Video konnte nicht erstellt werden. Prüfe, ob auf dem iPhone genug Platz frei ist, und versuch es noch einmal.")
            }
        }
    }

    private func note(_ text: String) -> some View {
        Text(text)
            .font(Stitch.Face.body)
            .foregroundStyle(Stitch.inkSoft)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var actions: some View {
        VStack(spacing: Stitch.Space.xs) {
            if !tooFew {
                switch phase {
                case .ready, .failed:
                    Button(phase == .failed ? "Noch einmal versuchen" : "Video erstellen", systemImage: "film", action: start)
                        .buttonStyle(StitchButton(primary: true))
                        .disabled(plan == nil)
                        .accessibilityIdentifier("recap-video-create")
                case .rendering:
                    Button("Abbrechen", action: cancel)
                        .buttonStyle(StitchButton())
                        .accessibilityIdentifier("recap-video-cancel")
                case .done:
                    Button("Video teilen", systemImage: "square.and.arrow.up") {
                        player?.pause()
                        sharing = true
                    }
                    .buttonStyle(StitchButton(primary: true))
                    .accessibilityIdentifier("recap-video-share")
                }
            }
            if phase != .rendering {
                Button("Schließen") { dismiss() }
                    .buttonStyle(TextActionButton())
                    .accessibilityIdentifier("recap-video-close")
            }
        }
        .padding(.horizontal, Stitch.Space.page)
        .padding(.vertical, Stitch.Space.xs)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .background(Stitch.paper)
    }

    private func prepare() {
        guard photoCount == nil else { return }
        let calendar = store.tripCalendar
        let sources = RecapVideoPlan.usable(store.data.tripMemories, calendar: calendar, root: store.root)
        plan = RecapVideoPlan(destination: store.data.trip.destination?.nilIfEmpty ?? store.tripName,
                              sources: sources, places: store.places, calendar: calendar)
        photoCount = sources.count
    }

    private func start() {
        guard let plan else { return }
        progress = 0
        phase = .rendering
        let zoom = !reduceMotion
        work = Task { @MainActor in
            do {
                let url = try RecapVideoRenderer.newOutputURL(city: plan.city)
                try await RecapVideoRenderer.render(plan, to: url, zoom: zoom) { progress = $0 }
                guard !Task.isCancelled else { return }
                player = AVPlayer(url: url)
                phase = .done(url)
                AccessibilityNotification.Announcement("Video ist fertig").post()
            } catch {
                // Nach „Abbrechen“ steht der Bildschirm schon wieder am Anfang.
                guard !Task.isCancelled else { return }
                phase = .failed
                AccessibilityNotification.Announcement("Video konnte nicht erstellt werden").post()
            }
        }
    }

    private func cancel() {
        work?.cancel()
        work = nil
        progress = 0
        phase = .ready
    }
}

/// `ShareLink` kann keine Ziele ausblenden. „Video sichern“ in Fotos bräuchte eine neue Berechtigung
/// (`NSPhotoLibraryAddUsageDescription`) und würde ohne sie abstürzen, deshalb dieses Blatt.
private struct RecapVideoShareSheet: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> UIActivityViewController {
        let controller = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        controller.excludedActivityTypes = [.saveToCameraRoll]
        return controller
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
