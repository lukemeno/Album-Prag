import Foundation
import Observation

/// The origin is metadata for the library UI only. It is deliberately not
/// inferred from the contents of a trip folder after a migration.
enum TripLibraryOrigin: String, Codable {
    case migrated
    case starter
    case blank
}

struct TripLibraryEntry: Codable, Identifiable, Equatable {
    let id: UUID
    let albumID: String
    var origin: TripLibraryOrigin
    var title: String
    var destination: String?
    var startDate: TripDay?
    var endDate: TripDay?
    var remoteTripID: UUID?
    var travelers: [String]
    var createdAt: Date
    var lastOpenedAt: Date?
    var unavailableReason: String?

    init(id: UUID = UUID(), albumID: String, origin: TripLibraryOrigin,
         title: String, destination: String? = nil, startDate: TripDay? = nil,
         endDate: TripDay? = nil, remoteTripID: UUID? = nil,
         travelers: [String] = [], createdAt: Date = Date(),
         lastOpenedAt: Date? = nil, unavailableReason: String? = nil) {
        self.id = id; self.albumID = albumID; self.origin = origin; self.title = title
        self.destination = destination; self.startDate = startDate; self.endDate = endDate
        self.remoteTripID = remoteTripID; self.travelers = travelers; self.createdAt = createdAt
        self.lastOpenedAt = lastOpenedAt; self.unavailableReason = unavailableReason
    }
}

struct TripLibraryIndex: Codable, Equatable {
    let version: Int
    var entries: [TripLibraryEntry]
    var lastOpenedID: UUID?

    init(version: Int = 1, entries: [TripLibraryEntry] = [], lastOpenedID: UUID? = nil) {
        self.version = version; self.entries = entries; self.lastOpenedID = lastOpenedID
    }

    private enum CodingKeys: String, CodingKey { case version, entries, lastOpenedID }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        version = try values.decodeIfPresent(Int.self, forKey: .version) ?? 1
        entries = try values.decodeIfPresent([TripLibraryEntry].self, forKey: .entries) ?? []
        lastOpenedID = try values.decodeIfPresent(UUID.self, forKey: .lastOpenedID)
    }
}

struct LegacyMigrationReceipt: Codable, Equatable {
    enum State: String, Codable { case copying, committed, removed }
    let id: UUID
    let state: State
    let sourceFiles: Int
    let sourceBytes: Int64
    let places: Int
    let documents: Int
    let memories: Int
    let albumID: String
    let committedAt: Date?
}

/// Eine entfernte Reise, deren Dateien noch im Papierkorb liegen.
struct DiscardedTrip: Identifiable, Equatable {
    /// Name des Ordners im Papierkorb. Dieselbe Reise kann dort mehrfach liegen.
    let id: String
    let title: String
    let startDate: TripDay?
    let endDate: TripDay?
    let wasShared: Bool
}

/// Owns the index and lifecycle of one or more AlbumStore folders. The index
/// is only a cache; each trip folder remains the source of truth.
@MainActor @Observable final class TripLibrary {
    let root: URL
    let legacyRoot: URL
    let shareInbox: ShareInbox
    private(set) var entries: [TripLibraryEntry] = []
    private(set) var hasDiscardedTrips = false
    private(set) var discardedTrips: [DiscardedTrip] = []
    private(set) var activeID: UUID?
    private(set) var activeStore: AlbumStore?
    var lastOpenedID: UUID? { indexLastOpenedID }
    var isManagingAccount = false
    var error: String?
    /// Reise, die nach dem Öffnen gleich ihre fertigen Reisen zeigt.
    var readyTripsID: UUID?
    /// Die Einladung ist noch auf dem Bildschirm. Solange wartet die Namensfrage.
    var isShowingInvitation = false
    /// Eben beigetretene Reise, bis die Begrüßung fertig ist.
    var joinedInvitationID: UUID?

    @ObservationIgnored private let availableCapacity: () -> Int64?
    @ObservationIgnored private let copier: (URL, URL) throws -> Void
    @ObservationIgnored private let storeFactory: (URL, ShareInbox, Bool) -> AlbumStore
    @ObservationIgnored private let indexWriter: ((Data, URL) throws -> Void)?
    @ObservationIgnored private let syncServiceFactory: () throws -> AlbumSyncService
    @ObservationIgnored private let fileManager: FileManager
    @ObservationIgnored private var removalsInProgress = Set<UUID>()
    @ObservationIgnored private var readOnlyIndex = false
    /// So lange wartet das Entfernen auf einen laufenden Abgleich. Tests setzen es kürzer.
    @ObservationIgnored var removalPatience: Duration = .seconds(10)
    @ObservationIgnored private var indexLastOpenedID: UUID?

    private var indexURL: URL { root.appendingPathComponent("library.json") }
    private var receiptURL: URL { root.appendingPathComponent("legacy-migration.json") }
    private var tripsURL: URL { root.appendingPathComponent("Trips", isDirectory: true) }
    private var trashURL: URL { root.appendingPathComponent("Trash", isDirectory: true) }
    private static let pristineCleanupMarker = "legacy-pristine-cleanup-v1"

    init(root: URL? = nil, legacyRoot: URL? = nil, shareInbox: ShareInbox = ShareInbox(),
         fileManager: FileManager = .default, availableCapacity: @escaping () -> Int64? = {
             guard let url = try? FileManager.default.url(for: .applicationSupportDirectory, in: .userDomainMask,
                                                          appropriateFor: nil, create: true) else { return nil }
             return try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
                 .volumeAvailableCapacityForImportantUsage
         }, copier: @escaping (URL, URL) throws -> Void = { source, destination in
             try FileManager.default.copyItem(at: source, to: destination)
         }, storeFactory: ((URL, ShareInbox, Bool) -> AlbumStore)? = nil,
         indexWriter: ((Data, URL) throws -> Void)? = nil,
         syncServiceFactory: (() throws -> AlbumSyncService)? = nil) {
        self.fileManager = fileManager
        self.syncServiceFactory = syncServiceFactory ?? { try SupabaseSync.configured() }
        self.shareInbox = shareInbox
        self.availableCapacity = availableCapacity
        self.copier = copier
        self.indexWriter = indexWriter
        self.storeFactory = storeFactory ?? { path, inbox, publishesContext in
            AlbumStore(root: path, shareInbox: inbox, publishesShareContext: publishesContext)
        }

        #if DEBUG
        if root == nil, let slot = ProcessInfo.processInfo.environment["ALBUM_TEST_STORE"], !slot.isEmpty {
            let safe = String(slot.filter { $0.isLetter || $0.isNumber || $0 == "-" || $0 == "_" })
            let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.root = support.appendingPathComponent("AlbumUITestLibraries", isDirectory: true)
                .appendingPathComponent(safe, isDirectory: true)
            self.legacyRoot = legacyRoot ?? support.appendingPathComponent("AlbumUITests", isDirectory: true)
                .appendingPathComponent(safe, isDirectory: true)
        } else {
            let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            self.root = root ?? support.appendingPathComponent("AlbumLibrary", isDirectory: true)
            self.legacyRoot = legacyRoot ?? support.appendingPathComponent("Album", isDirectory: true)
        }
        #else
        let support = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        self.root = root ?? support.appendingPathComponent("AlbumLibrary", isDirectory: true)
        self.legacyRoot = legacyRoot ?? support.appendingPathComponent("Album", isDirectory: true)
        #endif

        do {
            try fileManager.createDirectory(at: tripsURL, withIntermediateDirectories: true)
            refreshTrashStatus()
            loadIndex()
            if !readOnlyIndex { migrateLegacyIfNeeded() }
            rebuildIfNeeded()
            persistIndex()
        } catch {
            self.error = "Die Reisebibliothek konnte nicht geöffnet werden: \(error.localizedDescription)"
        }
    }

    /// Holt die Meldung ab. Wer sie selbst zeigt, verhindert damit ein zweites Fenster.
    func takeError() -> String? {
        defer { error = nil }
        return error
    }

    private var resumeID: UUID? {
        indexLastOpenedID.flatMap { candidate in
            entries.contains(where: { $0.id == candidate && $0.unavailableReason == nil }) ? candidate : nil
        } ?? entries.first(where: { $0.unavailableReason == nil && folderExists($0.id) })?.id
    }

    /// Neuer eigener Name für alle Reisen auf diesem iPhone. Die offene Reise ändert ihr Store,
    /// die anderen werden direkt in ihrer Datei umgeschrieben und beim nächsten Öffnen abgeglichen.
    func renameMe(to input: String) {
        let name = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let store = activeStore, !name.isEmpty else { return }
        let old = store.me
        store.myName = name
        guard old != name else { return }
        store.renameMe(from: old, to: name)
        refreshActiveEntry()
        for entry in entries where entry.id != activeID && entry.unavailableReason == nil {
            guard var data = loadAlbum(at: tripURL(entry.id)), data.renameParticipant(from: old, to: name),
                  let bytes = try? JSONEncoder().encode(data) else { continue }
            do { try bytes.write(to: tripURL(entry.id).appendingPathComponent("album.json"), options: .atomic) }
            catch { self.error = "Dein neuer Name konnte nicht in allen Reisen gespeichert werden." }
        }
    }

    func openIdeaCount(for name: String) -> Int {
        guard let id = resumeID, let data = loadAlbum(at: tripURL(id)) else { return 0 }
        let me = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return data.places.lazy.filter { !$0.deleted && AlbumStore.isOpen($0, for: me.isEmpty ? "Ich" : me) }.count
    }

    @discardableResult
    func restoreLastOpenedTrip() -> Bool {
        guard !isManagingAccount, let id = resumeID else { return false }
        return open(id)
    }

    @discardableResult
    func open(_ id: UUID) -> Bool {
        guard !fileManager.fileExists(atPath: removalMarker(id).path) else {
            error = "Die Entfernung dieser Reise ist noch offen. Bitte wähle erneut „Reise löschen“."
            return false
        }
        guard let entry = entries.first(where: { $0.id == id }) else { return false }
        if let reason = entry.unavailableReason {
            // Vielleicht fehlte die Datei nur kurz, etwa bei gesperrtem Gerät. Jeder Tipp versucht es neu.
            guard loadAlbum(at: tripURL(id))?.albumID == entry.albumID else {
                error = reason + " Du kannst sie über „Reise löschen“ aus der Übersicht nehmen."
                return false
            }
        }
        if activeID == id, activeStore != nil {
            refreshActiveEntry()
            return true
        }
        guard folderExists(id) else {
            markUnavailable(id, reason: "Der Reiseordner fehlt.")
            error = "Die Dateien dieser Reise fehlen auf diesem iPhone."
            return false
        }
        // Build and validate the candidate first. A corrupt target must not
        // deactivate the currently usable trip.
        let store = storeFactory(tripURL(id), shareInbox, false)
        guard !store.loadFailed else {
            let reason = store.error ?? "Die Reise konnte nicht geladen werden."
            markUnavailable(id, reason: reason)
            error = reason
            return false
        }
        if let current = activeStore {
            current.stopOwnedCallbacks()
            Task { await current.shutdown() }
        }
        activeID = id
        activeStore = store
        indexLastOpenedID = id
        refreshActiveEntry()
        store.activateShareContext()
        store.publishShareContext()
        store.drainShareQueue()
        persistIndex()
        return true
    }

    @discardableResult
    func showLibrary() -> Bool {
        refreshActiveEntry()
        // Das Teilen-Ziel bleibt die zuletzt geöffnete Reise, auch wenn die Übersicht zu sehen ist.
        if let store = activeStore { store.stopOwnedCallbacks(); Task { await store.shutdown() } }
        activeStore = nil; activeID = nil
        return persistIndex()
    }

    @discardableResult
    func createBlankTrip(title: String = "Neue Reise", destination: String? = nil,
                         startDate: TripDay? = nil, endDate: TripDay? = nil) -> UUID? {
        createTrip(origin: .blank, title: title, destination: destination,
                   startDate: startDate, endDate: endDate, includeExamples: false)
    }

    /// Kept for callers that offer an explicit “starter” choice. Starter data is
    /// intentionally blank in the current product; no Prague examples are
    /// inserted into new trips.
    @discardableResult
    func createStarterTrip(title: String = "Neue Reise", destination: String? = nil) -> UUID? {
        createTrip(origin: .starter, title: title, destination: destination,
                   startDate: nil, endDate: nil, includeExamples: false)
    }

    enum Removal: Equatable { case deviceOnly, deleteForEveryone, leave }

    /// A shared trip is deleted for everyone by its owner and left by members.
    /// Without a server membership (never shared, already deleted, or left on
    /// another path) only this device's copy remains to remove.
    func removal(for id: UUID) async throws -> Removal {
        guard let remote = entries.first(where: { $0.id == id })?.remoteTripID else { return .deviceOnly }
        switch try await syncServiceFactory().tripRole(tripID: remote) {
        case .owner: return .deleteForEveryone
        case .member: return .leave
        case nil: return .deviceOnly
        }
    }

    enum RemovalFailure: LocalizedError {
        case localAfterServer(Removal), busy
        var errorDescription: String? {
            switch self {
            case .busy: return "Die Reise wird gerade abgeglichen oder entfernt. Bitte warte einen Moment."
            case .localAfterServer(let kind):
                let done = kind == .leave ? "Du hast die Reise verlassen." : "Die Reise wurde auf dem Server gelöscht."
                return done + " Die lokale Kopie konnte nicht entfernt werden. Wähle erneut „Reise löschen“."
            }
        }
    }

    private func removalMarker(_ id: UUID) -> URL {
        root.appendingPathComponent("removal-\(id.uuidString).pending")
    }

    func remove(_ id: UUID, as removal: Removal) async throws {
        guard !readOnlyIndex else { throw CocoaError(.fileWriteNoPermission) }
        guard removalsInProgress.insert(id).inserted else { throw RemovalFailure.busy }
        defer { removalsInProgress.remove(id) }
        let marker = removalMarker(id)
        let remote = entries.first(where: { $0.id == id })?.remoteTripID
        if removal != .deviceOnly, let remote {
            let service = try syncServiceFactory()
            let wasActive = activeID == id
            // Ein laufender Abgleich ist gleich fertig. Erst wenn er hängt, soll die Person es noch einmal versuchen.
            if wasActive, let store = activeStore, !(await store.waitForSync(upTo: removalPatience)) { throw RemovalFailure.busy }
            // Persist the guard before the request. A crash or failed local rollback must
            // never reopen the old invitation and silently rejoin a departed member.
            let pending = fileManager.fileExists(atPath: marker.path)
            if !pending { try Data(remote.uuidString.utf8).write(to: marker, options: .withoutOverwriting) }
            let result: TripLifecycleResponse
            do {
                if wasActive, !showLibrary() { throw CocoaError(.fileWriteUnknown) }
                result = try await service.endMembership(tripID: remote, deleteForEveryone: removal == .deleteForEveryone)
            } catch {
                if !pending { try fileManager.removeItem(at: marker) }
                if wasActive, activeID == nil { _ = open(id) }
                throw error
            }
            guard removeTripFromDevice(id) else { throw RemovalFailure.localAfterServer(removal) }
            if removal == .deleteForEveryone, let notice = result.cleanupNotice {
                error = notice
            }
        } else {
            guard removeTripFromDevice(id) else { throw CocoaError(.fileWriteUnknown) }
        }
        if fileManager.fileExists(atPath: marker.path) { try? fileManager.removeItem(at: marker) }
    }

    /// Keep a rollback copy until the library index and any migration receipt agree.
    @discardableResult
    func removeTripFromDevice(_ id: UUID) -> Bool {
        guard !readOnlyIndex, let index = entries.firstIndex(where: { $0.id == id }) else { return false }
        if activeID == id, !showLibrary() { return false }
        let entry = entries[index]
        let previousID = indexLastOpenedID
        let source = tripURL(id)
        let staged = trashURL.appendingPathComponent("\(id.uuidString)-\(UUID().uuidString)", isDirectory: true)
        do {
            if folderExists(id) {
                try ensureTrashDirectory()
                try fileManager.moveItem(at: source, to: staged)
                refreshTrashStatus()
            }
        } catch {
            self.error = "Die Reise konnte nicht entfernt werden. \(error.localizedDescription)"
            return false
        }
        entries.remove(at: index)
        if previousID == id { indexLastOpenedID = nil }
        defer { dropStaleShareContext() }
        guard persistIndex(), markMigrationRemoved(entry) else {
            entries.insert(entry, at: index)
            indexLastOpenedID = previousID
            if fileManager.fileExists(atPath: staged.path) {
                do { try fileManager.moveItem(at: staged, to: source) }
                catch { self.error = "Die Reise konnte nicht wiederhergestellt werden. Die lokale Kopie bleibt im Papierkorb." }
            }
            refreshTrashStatus()
            persistIndex()
            return false
        }
        return true
    }

    /// Vergisst das Teilen-Ziel, wenn es die Reise hier nicht mehr gibt.
    func dropStaleShareContext() {
        guard let context = shareInbox.loadContext(),
              !entries.contains(where: { $0.albumID == context.albumID && $0.unavailableReason == nil }) else { return }
        try? shareInbox.clearContext()
    }

    private func markMigrationRemoved(_ entry: TripLibraryEntry) -> Bool {
        guard entry.origin == .migrated else { return true }
        if fileManager.fileExists(atPath: receiptURL.path) {
            guard let receipt = try? JSONDecoder().decode(LegacyMigrationReceipt.self, from: Data(contentsOf: receiptURL)) else { return false }
            guard receipt.id == entry.id else { return true }
            guard receipt.albumID == entry.albumID else { return false }
            return writeRemovedReceipt(receipt)
        }
        // Joined trips also have the migrated origin. The local album ID, not
        // the shared server ID, identifies a copy of the old single album.
        guard fileManager.fileExists(atPath: legacyRoot.appendingPathComponent("album.json").path) else { return true }
        guard let source = loadAlbum(at: legacyRoot) else { return false }
        guard source.albumID == entry.albumID else { return true }
        return writeReceipt(LegacyMigrationReceipt(id: entry.id, state: .removed,
                                                   sourceFiles: treeFiles(legacyRoot), sourceBytes: treeBytes(legacyRoot),
                                                   places: source.places.count, documents: source.documents.count,
                                                   memories: source.tripMemories.count, albumID: source.albumID, committedAt: nil))
    }

    private func writeRemovedReceipt(_ receipt: LegacyMigrationReceipt) -> Bool {
        writeReceipt(LegacyMigrationReceipt(id: receipt.id, state: .removed,
                                            sourceFiles: receipt.sourceFiles, sourceBytes: receipt.sourceBytes,
                                            places: receipt.places, documents: receipt.documents, memories: receipt.memories,
                                            albumID: receipt.albumID, committedAt: receipt.committedAt))
    }

    private func requireDirectory(_ url: URL) throws {
        let attributes = try fileManager.attributesOfItem(atPath: url.path)
        guard attributes[.type] as? FileAttributeType == .typeDirectory else { throw CocoaError(.fileWriteNoPermission) }
    }

    private func ensureTrashDirectory() throws {
        if !fileManager.fileExists(atPath: trashURL.path) {
            try fileManager.createDirectory(at: trashURL, withIntermediateDirectories: false)
        }
        try requireDirectory(trashURL)
    }

    private func refreshTrashStatus() {
        discardedTrips = []
        guard fileManager.fileExists(atPath: trashURL.path) else { hasDiscardedTrips = false; return }
        do {
            try requireDirectory(trashURL)
            let folders = try fileManager.contentsOfDirectory(at: trashURL, includingPropertiesForKeys: nil)
            hasDiscardedTrips = !folders.isEmpty
            discardedTrips = folders.compactMap { url in
                guard let id = discardedID(url), let data = loadAlbum(at: url) else { return nil }
                let entry = makeEntry(id: id, origin: .blank, data: data)
                return DiscardedTrip(id: url.lastPathComponent, title: entry.title, startDate: entry.startDate,
                                     endDate: entry.endDate, wasShared: data.collaboration != nil)
            }.sorted { $0.title.localizedStandardCompare($1.title) == .orderedAscending }
        } catch {
            hasDiscardedTrips = false
            self.error = "Der Papierkorb ist nicht verfügbar."
        }
    }

    private func discardedID(_ url: URL) -> UUID? {
        let name = url.lastPathComponent
        guard name.dropFirst(36).first == "-", let id = UUID(uuidString: String(name.prefix(36))),
              (try? requireDirectory(url)) != nil else { return nil }
        let suffix = String(name.dropFirst(37))
        return UUID(uuidString: suffix) != nil || UInt64(suffix) != nil ? id : nil
    }

    private func isMissingLegacyPlaceholder(_ entry: TripLibraryEntry, for receipt: LegacyMigrationReceipt) -> Bool {
        entry.id == receipt.id && entry.albumID == receipt.albumID && entry.origin == .migrated
            && entry.unavailableReason == "Die migrierte Reise fehlt." && entry.title == "Nicht verfügbar"
            && entry.remoteTripID == nil
    }

    private func alreadyDiscarded(_ receipt: LegacyMigrationReceipt) -> Bool {
        guard !folderExists(receipt.id),
              !entries.contains(where: { $0.id == receipt.id && !isMissingLegacyPlaceholder($0, for: receipt) }),
              (try? requireDirectory(trashURL)) != nil,
              let urls = try? fileManager.contentsOfDirectory(at: trashURL, includingPropertiesForKeys: nil)
        else { return false }
        return urls.contains { url in
            discardedID(url) == receipt.id && loadAlbum(at: url)?.albumID == receipt.albumID
        }
    }

    /// Holt eine entfernte Reise mit Fotos und PDFs zurück. Eine Gruppenreise kommt als eigene zurück,
    /// denn mit dem Entfernen endete auch der Zugang zur Gruppe.
    @discardableResult
    func restoreDiscardedTrip(_ trip: DiscardedTrip) -> UUID? {
        let folder = trashURL.appendingPathComponent(trip.id, isDirectory: true)
        guard !readOnlyIndex, (try? requireDirectory(trashURL)) != nil, let old = discardedID(folder),
              var data = loadAlbum(at: folder) else {
            error = "Diese Reise lässt sich nicht mehr wiederherstellen."
            return nil
        }
        // Liegt dieselbe Reise schon wieder in der Übersicht, bekommt die alte Kopie eine eigene Kennung.
        let inUse = folderExists(old) || entries.contains { $0.id == old && $0.unavailableReason == nil }
        let id = inUse ? UUID() : old
        let target = tripURL(id)
        let previous = entries
        do {
            let file = folder.appendingPathComponent("album.json")
            let original = try Data(contentsOf: file)
            if data.collaboration != nil || inUse {
                if inUse { data.albumID = UUID().uuidString }
                data.continueAsOwnTrip { self.fileManager.fileExists(atPath: folder.appendingPathComponent($0).path) }
                try JSONEncoder().encode(data).write(to: file, options: .atomic)
            }
            do {
                try fileManager.moveItem(at: folder, to: target)
                entries.removeAll { $0.id == id }
                entries.append(makeEntry(id: id, origin: .blank, data: data))
                guard persistIndex() else { throw CocoaError(.fileWriteUnknown) }
            } catch {
                entries = previous
                if folderExists(id) { try? fileManager.moveItem(at: target, to: folder) }
                try? original.write(to: file, options: .atomic)
                throw error
            }
        } catch {
            refreshTrashStatus()
            self.error = "Die Reise konnte nicht wiederhergestellt werden. \(error.localizedDescription)"
            return nil
        }
        try? fileManager.removeItem(at: removalMarker(id))
        refreshTrashStatus()
        return id
    }

    /// Only purge explicitly discarded copies. Never follow links or remove a failed rollback.
    func emptyTrash() throws {
        if !fileManager.fileExists(atPath: trashURL.path) { hasDiscardedTrips = false; return }
        guard !readOnlyIndex else { throw CocoaError(.fileWriteNoPermission) }
        try requireDirectory(trashURL)
        let files = try fileManager.contentsOfDirectory(at: trashURL, includingPropertiesForKeys: nil)
        for url in files {
            guard let id = discardedID(url), !folderExists(id),
                  !entries.contains(where: { $0.id == id }) else { continue }
            try fileManager.removeItem(at: url)
        }
        refreshTrashStatus()
        if hasDiscardedTrips { throw CocoaError(.fileWriteNoPermission) }
        try fileManager.removeItem(at: trashURL)
    }

    /// Keep local copies available, but never offer an invitation from a deleted identity.
    @discardableResult
    func invalidateSharedInvitations() -> Bool {
        guard activeStore == nil, !readOnlyIndex, removalsInProgress.isEmpty else { return false }
        do { try requireDirectory(tripsURL) } catch { return false }
        var complete = true
        for entry in entries {
            let folder = tripURL(entry.id)
            let file = folder.appendingPathComponent("album.json")
            do {
                try requireDirectory(folder)
                guard entry.unavailableReason == nil,
                      try fileManager.attributesOfItem(atPath: file.path)[.type] as? FileAttributeType == .typeRegular,
                      var album = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any],
                      album["albumID"] as? String == entry.albumID else {
                    if entry.remoteTripID != nil { complete = false }
                    continue
                }
                guard var link = album["collaboration"] as? [String: Any] else {
                    if entry.remoteTripID != nil { complete = false }
                    continue
                }
                link.removeValue(forKey: "inviteToken")
                link["requiresInvitation"] = true
                album["collaboration"] = link
                try JSONSerialization.data(withJSONObject: album).write(to: file, options: .atomic)
            } catch {
                complete = false
            }
        }
        return complete
    }

    /// Re-reads folder metadata without constructing AlbumStores for every
    /// trip. This is used after a background import or a scene transition.
    func refreshEntries() {
        rebuildIfNeeded()
        persistIndex()
    }

    func refreshActiveEntry() {
        guard let id = activeID, let store = activeStore,
              let index = entries.firstIndex(where: { $0.id == id }) else { return }
        let trip = store.data.trip
        var entry = entries[index]
        let trimmedTitle = trip.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.title = (trimmedTitle?.isEmpty == false ? trimmedTitle : nil) ?? trip.destination ?? entry.title
        entry.destination = trip.destination
        entry.startDate = trip.startDate; entry.endDate = trip.endDate
        entry.remoteTripID = store.data.collaboration?.tripID
        entry.travelers = trip.travelers ?? []
        entry.lastOpenedAt = Date()
        entry.unavailableReason = nil
        entries[index] = entry
        persistIndex()
    }

    /// Joins into a new folder first. A duplicate remote trip is discarded
    /// before it can replace the active trip or alter the index.
    func joinInvitation(_ url: URL) async throws -> UUID {
        guard !isManagingAccount else { throw RemovalFailure.busy }
        let previousLastOpenedID = indexLastOpenedID
        let id = UUID()
        let staging = root.appendingPathComponent(".staging-\(id.uuidString)", isDirectory: true)
        var destination: URL?
        try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
        try writeBlankAlbum(to: staging)
        let stagedStore = storeFactory(staging, shareInbox, false)
        do {
            try await stagedStore.joinSharedTrip(url: url)
            guard let grant = stagedStore.data.collaboration else { throw AlbumSyncError.missingTrip }
            let remoteID = grant.tripID
            guard stagedStore.persist() else { throw CocoaError(.fileWriteUnknown) }
            // Look up duplicates only after the last suspension. A concurrent
            // join may publish the same trip while this store shuts down.
            await stagedStore.shutdown()
            guard !isManagingAccount else { throw RemovalFailure.busy }
            if let existing = entries.first(where: { $0.remoteTripID == remoteID && $0.unavailableReason == nil }) {
                guard !removalsInProgress.contains(existing.id) else { throw RemovalFailure.busy }
                let marker = removalMarker(existing.id)
                let wasActive = activeID == existing.id
                if !wasActive {
                    // Refresh only the grant, including when a previous removal left a retained copy.
                    guard var local = loadAlbum(at: tripURL(existing.id)), local.albumID == existing.albumID,
                          local.collaboration?.tripID == remoteID else { throw CocoaError(.fileReadCorruptFile) }
                    local.collaboration = grant
                    try JSONEncoder().encode(local).write(to: tripURL(existing.id).appendingPathComponent("album.json"), options: .atomic)
                    if fileManager.fileExists(atPath: marker.path) { try fileManager.removeItem(at: marker) }
                }
                try? fileManager.removeItem(at: staging)
                guard open(existing.id) else { throw CocoaError(.fileReadUnknown) }
                if wasActive, let store = activeStore {
                    try await store.acceptVerifiedInvitation(grant)
                    guard activeStore === store else { throw CancellationError() }
                }
                return existing.id
            }
            let destinationURL = tripURL(id)
            destination = destinationURL
            try fileManager.moveItem(at: staging, to: destinationURL)
            let entry = makeEntry(id: id, origin: .migrated, data: stagedStore.data)
            entries.append(entry)
            guard persistIndex() else { throw CocoaError(.fileWriteUnknown) }
            _ = open(id)
            return id
        } catch {
            stagedStore.stopOwnedCallbacks()
            try? fileManager.removeItem(at: staging)
            if let destination { try? fileManager.removeItem(at: destination) }
            entries.removeAll { $0.id == id }
            if indexLastOpenedID == id { indexLastOpenedID = previousLastOpenedID }
            await stagedStore.shutdown()
            throw error
        }
    }

    // MARK: - Index and migration

    private func loadIndex() {
        guard fileManager.fileExists(atPath: indexURL.path) else { return }
        do {
            let index = try JSONDecoder().decode(TripLibraryIndex.self, from: Data(contentsOf: indexURL))
            entries = index.entries; indexLastOpenedID = index.lastOpenedID
            if index.version > 1 {
                readOnlyIndex = true
                error = "Diese Reisebibliothek stammt aus einer neueren App-Version und wird nur gelesen."
            }
        } catch {
            let backup = root.appendingPathComponent("library.corrupt-\(Int(Date().timeIntervalSince1970)).json")
            try? fileManager.moveItem(at: indexURL, to: backup)
            self.error = "Der Bibliotheksindex war beschädigt und wurde neu aufgebaut."
        }
    }

    private func rebuildIfNeeded() {
        let scanned = scanFolders()
        var byID = Dictionary(uniqueKeysWithValues: entries.map { ($0.id, $0) })
        for entry in scanned {
            if let old = byID[entry.id], old.unavailableReason != nil { continue }
            if let old = byID[entry.id] {
                var refreshed = entry
                refreshed.origin = old.origin
                refreshed.createdAt = old.createdAt
                refreshed.lastOpenedAt = old.lastOpenedAt
                byID[entry.id] = refreshed
            } else {
                byID[entry.id] = entry
            }
        }
        entries = byID.values.sorted { $0.createdAt < $1.createdAt }
        if let last = indexLastOpenedID, !entries.contains(where: { $0.id == last }) { indexLastOpenedID = nil }
    }

    private func migrateLegacyIfNeeded() {
        let sourceAlbum = legacyRoot.appendingPathComponent("album.json")
        guard fileManager.fileExists(atPath: sourceAlbum.path) else { return }
        let sourceData: AlbumData
        let sourceBytes: Data
        do {
            sourceBytes = try Data(contentsOf: sourceAlbum)
            sourceData = try JSONDecoder().decode(AlbumData.self, from: sourceBytes)
        } catch {
            self.error = "Der bisherige Reisebestand konnte nicht gelesen werden; er bleibt unverändert."
            return
        }

        let previous = try? JSONDecoder().decode(LegacyMigrationReceipt.self, from: Data(contentsOf: receiptURL))
        if let previous, previous.albumID == sourceData.albumID,
           previous.state == .removed || (previous.state == .committed && alreadyDiscarded(previous) && writeRemovedReceipt(previous)) {
            if !folderExists(previous.id) {
                entries.removeAll { isMissingLegacyPlaceholder($0, for: previous) }
            }
            return
        }
        if let previous, previous.state == .committed {
            if folderExists(previous.id), let targetData = loadAlbum(at: tripURL(previous.id)),
               targetData.albumID == previous.albumID {
                if let index = entries.firstIndex(where: { $0.id == previous.id }), entries[index].albumID != targetData.albumID {
                    entries[index].unavailableReason = "Die migrierte Reise gehört zu einer anderen Identität."
                } else {
                    ensureEntry(id: previous.id, origin: .migrated, data: targetData)
                }
            } else {
                ensureUnavailableEntry(id: previous.id, albumID: previous.albumID, reason: "Die migrierte Reise fehlt.")
            }
            return
        }

        if previous == nil, scanFolders().contains(where: { $0.albumID == sourceData.albumID }) { return }
        let id = previous?.id ?? UUID()
        let target = tripURL(id)
        // The index is only a cache. A valid target matching the receipt's
        // album identity is authoritative even after an index corruption;
        // preserve user edits and finish the pending receipt commit.
        if previous?.state == .copying,
           let targetData = loadAlbum(at: target),
           targetData.albumID == previous?.albumID {
            let recoveredData: AlbumData
            do {
                recoveredData = try cleanupPristineTemplates(in: target)
            } catch {
                ensureUnavailableEntry(id: id, albumID: previous?.albumID ?? targetData.albumID,
                                       reason: "Die angefangene Migration konnte nicht abgeschlossen werden.")
                _ = persistIndex()
                return
            }
            if let index = entries.firstIndex(where: { $0.id == id }) {
                guard entries[index].albumID == recoveredData.albumID else {
                    entries[index].unavailableReason = "Die angefangene Migration ist beschädigt oder nicht verfügbar."
                    _ = persistIndex()
                    return
                }
                entries[index].unavailableReason = nil
            } else {
                ensureEntry(id: id, origin: .migrated, data: recoveredData)
            }
            guard persistIndex() else { return }
            let committed = LegacyMigrationReceipt(id: id, state: .committed,
                                                   sourceFiles: previous?.sourceFiles ?? treeFiles(legacyRoot),
                                                   sourceBytes: previous?.sourceBytes ?? treeBytes(legacyRoot),
                                                   places: recoveredData.places.count,
                                                   documents: recoveredData.documents.count,
                                                   memories: recoveredData.tripMemories.count,
                                                   albumID: recoveredData.albumID, committedAt: Date())
            _ = writeReceipt(committed)
            return
        }
        if previous?.state == .copying, let index = entries.firstIndex(where: { $0.id == id }) {
            // An indexed target that is missing, corrupt, or belongs to a
            // different album must not be silently restored from legacy.
            entries[index].unavailableReason = "Die angefangene Migration ist beschädigt oder nicht verfügbar."
            _ = persistIndex()
            return
        }
        if previous?.state == .copying, fileManager.fileExists(atPath: target.path) {
            // An existing but corrupt/foreign target is quarantined in place.
            // Its PDFs, images and other sidecars may contain user work; only
            // a completely missing target is safe to reconstruct from legacy.
            ensureUnavailableEntry(id: id, albumID: previous?.albumID ?? sourceData.albumID,
                                   reason: "Die angefangene Migration ist beschädigt oder nicht verfügbar.")
            _ = persistIndex()
            return
        }
        let sourceSize = treeBytes(legacyRoot)
        if let capacity = availableCapacity(), capacity < Int64(Double(max(sourceSize, 0)) * 1.2) + 50_000_000 {
            error = "Nicht genügend Speicherplatz für die Reisekopie. Sie wird beim nächsten Start erneut versucht."
            return
        }
        let receipt = LegacyMigrationReceipt(id: id, state: .copying, sourceFiles: treeFiles(legacyRoot),
                                             sourceBytes: sourceSize, places: sourceData.places.count,
                                             documents: sourceData.documents.count, memories: sourceData.tripMemories.count,
                                             albumID: sourceData.albumID, committedAt: nil)
        guard writeReceipt(receipt) else { return }
        let staging = root.appendingPathComponent(".staging-\(id.uuidString)", isDirectory: true)
        try? fileManager.removeItem(at: staging)
        do {
            if !fileManager.fileExists(atPath: target.path) {
                try copier(legacyRoot, staging)
                guard treesEqual(legacyRoot, staging), loadAlbum(at: staging)?.albumID == sourceData.albumID else {
                    throw CocoaError(.fileReadCorruptFile)
                }
                try fileManager.moveItem(at: staging, to: target)
            }
            let copied = try cleanupPristineTemplates(in: target)
            ensureEntry(id: id, origin: .migrated, data: copied)
            guard persistIndex() else { throw CocoaError(.fileWriteUnknown) }
            let committed = LegacyMigrationReceipt(id: id, state: .committed, sourceFiles: receipt.sourceFiles,
                                                   sourceBytes: receipt.sourceBytes, places: copied.places.count,
                                                   documents: copied.documents.count, memories: copied.tripMemories.count,
                                                   albumID: copied.albumID, committedAt: Date())
            _ = writeReceipt(committed)
        } catch {
            try? fileManager.removeItem(at: staging)
            // The target was unindexed at the start of this copy path. Do not
            // let a failed index commit expose it to the next folder scan.
            try? fileManager.removeItem(at: target)
            entries.removeAll { $0.id == id }
            if indexLastOpenedID == id { indexLastOpenedID = nil }
            self.error = "Die Reise konnte noch nicht übernommen werden: \(error.localizedDescription)"
        }
    }

    private func createTrip(origin: TripLibraryOrigin, title: String, destination: String?,
                            startDate: TripDay?, endDate: TripDay?, includeExamples: Bool) -> UUID? {
        if let startDate, let endDate {
            guard endDate >= startDate else {
                error = "Bitte wähle einen gültigen Reisezeitraum."
                return nil
            }
        } else if startDate != nil || endDate != nil {
            error = "Bitte wähle einen gültigen Reisezeitraum."
            return nil
        }
        let id = UUID()
        let staging = root.appendingPathComponent(".staging-\(id.uuidString)", isDirectory: true)
        let target = tripURL(id)
        let previousEntries = entries
        let previousLastOpenedID = indexLastOpenedID
        do {
            try fileManager.createDirectory(at: staging, withIntermediateDirectories: true)
            try writeBlankAlbum(to: staging, title: title, destination: destination,
                                startDate: startDate, endDate: endDate, includeExamples: includeExamples)
            try fileManager.moveItem(at: staging, to: target)
            guard let data = loadAlbum(at: target) else { throw CocoaError(.fileReadCorruptFile) }
            entries.append(makeEntry(id: id, origin: origin, data: data))
            guard persistIndex() else { throw CocoaError(.fileWriteUnknown) }
            return id
        } catch {
            try? fileManager.removeItem(at: staging)
            try? fileManager.removeItem(at: target)
            entries = previousEntries
            indexLastOpenedID = previousLastOpenedID
            self.error = "Die neue Reise konnte nicht angelegt werden: \(error.localizedDescription)"
            return nil
        }
    }

    private func writeBlankAlbum(to folder: URL, title: String? = nil, destination: String? = nil,
                                 startDate: TripDay? = nil, endDate: TripDay? = nil,
                                 includeExamples: Bool = false) throws {
        var data = AlbumData()
        if !includeExamples { data.places = [] }
        data.schemaVersion = 2
        data.trip = TripInfo()
        data.trip.hotel = ""
        data.trip.planningSchemaVersion = 2
        data.trip.title = title
        data.trip.destination = destination
        data.trip.startDate = startDate
        data.trip.endDate = endDate
        try JSONEncoder().encode(data).write(to: folder.appendingPathComponent("album.json"), options: .atomic)
    }

    /// Removes only exact untouched built-in templates from the migrated copy.
    /// The old folder is never changed. Shared trips retain a tombstone so
    /// other members receive the cleanup through normal place sync.
    private func cleanupPristineTemplates(in folder: URL) throws -> AlbumData {
        let marker = folder.appendingPathComponent(Self.pristineCleanupMarker)
        if fileManager.fileExists(atPath: marker.path) {
            guard let data = loadAlbum(at: folder) else { throw CocoaError(.fileReadCorruptFile) }
            return data
        }
        guard var data = loadAlbum(at: folder) else { throw CocoaError(.fileReadCorruptFile) }
        let templates = Place.examples
        var changed = false
        if data.collaboration != nil {
            for index in data.places.indices where templates.contains(data.places[index]) {
                data.places[index].deleted = true
                data.places[index].updatedAt = Date()
                data.dirty.insert(data.places[index].id)
                changed = true
            }
        } else {
            let before = data.places.count
            data.places.removeAll { templates.contains($0) }
            changed = before != data.places.count
        }
        // Do not re-encode an already edited target when cleanup has nothing
        // to remove: preserving its bytes avoids turning a valid user copy
        // into a formatting-only mutation during crash recovery.
        if changed {
            try JSONEncoder().encode(data).write(to: folder.appendingPathComponent("album.json"), options: .atomic)
        }
        try Data(Self.pristineCleanupMarker.utf8).write(to: marker, options: .atomic)
        return data
    }

    private func makeEntry(id: UUID, origin: TripLibraryOrigin, data: AlbumData) -> TripLibraryEntry {
        let trimmedTitle = data.trip.title?.trimmingCharacters(in: .whitespacesAndNewlines)
        let title = (trimmedTitle?.isEmpty == false ? trimmedTitle : nil) ?? data.trip.destination ?? "Neue Reise"
        return TripLibraryEntry(id: id, albumID: data.albumID, origin: origin,
                                title: title,
                                destination: data.trip.destination, startDate: data.trip.startDate, endDate: data.trip.endDate,
                                remoteTripID: data.collaboration?.tripID, travelers: data.trip.travelers ?? [])
    }

    private func ensureEntry(id: UUID, origin: TripLibraryOrigin, data: AlbumData) {
        let entry = makeEntry(id: id, origin: origin, data: data)
        if let index = entries.firstIndex(where: { $0.id == id }) {
            var refreshed = entry
            refreshed.origin = entries[index].origin
            refreshed.createdAt = entries[index].createdAt
            refreshed.lastOpenedAt = entries[index].lastOpenedAt
            entries[index] = refreshed
        } else {
            entries.append(entry)
        }
    }

    private func ensureUnavailableEntry(id: UUID, albumID: String, reason: String) {
        if let index = entries.firstIndex(where: { $0.id == id }) { entries[index].unavailableReason = reason; return }
        entries.append(TripLibraryEntry(id: id, albumID: albumID, origin: .migrated, title: "Nicht verfügbar", unavailableReason: reason))
    }

    private func markUnavailable(_ id: UUID, reason: String) {
        if let index = entries.firstIndex(where: { $0.id == id }) { entries[index].unavailableReason = reason; persistIndex() }
    }

    @discardableResult private func persistIndex() -> Bool {
        guard !readOnlyIndex else { return false }
        do {
            try fileManager.createDirectory(at: root, withIntermediateDirectories: true)
            let index = TripLibraryIndex(entries: entries.sorted { $0.createdAt < $1.createdAt }, lastOpenedID: indexLastOpenedID)
            let bytes = try JSONEncoder().encode(index)
            if let indexWriter { try indexWriter(bytes, indexURL) }
            else { try bytes.write(to: indexURL, options: .atomic) }
            return true
        } catch { self.error = "Der Bibliotheksindex konnte nicht gespeichert werden: \(error.localizedDescription)"; return false }
    }

    private func writeReceipt(_ receipt: LegacyMigrationReceipt) -> Bool {
        do { try JSONEncoder().encode(receipt).write(to: receiptURL, options: .atomic); return true }
        catch { self.error = "Der Migrationsbeleg konnte nicht gespeichert werden: \(error.localizedDescription)"; return false }
    }

    private func scanFolders() -> [TripLibraryEntry] {
        guard let urls = try? fileManager.contentsOfDirectory(at: tripsURL, includingPropertiesForKeys: [.isDirectoryKey], options: .skipsHiddenFiles) else { return [] }
        return urls.compactMap { url in
            guard let id = UUID(uuidString: url.lastPathComponent), let data = loadAlbum(at: url) else { return nil }
            return makeEntry(id: id, origin: .migrated, data: data)
        }
    }

    private func folderExists(_ id: UUID) -> Bool { fileManager.fileExists(atPath: tripURL(id).path) }
    private func tripURL(_ id: UUID) -> URL { tripsURL.appendingPathComponent(id.uuidString, isDirectory: true) }
    private func loadAlbum(at folder: URL) -> AlbumData? {
        guard let bytes = try? Data(contentsOf: folder.appendingPathComponent("album.json")) else { return nil }
        return try? JSONDecoder().decode(AlbumData.self, from: bytes)
    }

    private func treeFiles(_ folder: URL) -> Int {
        guard let enumerator = fileManager.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey], options: []) else { return 0 }
        return enumerator.compactMap { ($0 as? URL).flatMap { (try? $0.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true ? nil : $0 } }.count
    }

    private func treeBytes(_ folder: URL) -> Int64 {
        guard let enumerator = fileManager.enumerator(at: folder, includingPropertiesForKeys: [.isDirectoryKey, .fileSizeKey], options: []) else { return 0 }
        return enumerator.reduce(Int64(0)) { total, item in
            guard let url = item as? URL, let values = try? url.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey]), values.isDirectory != true else { return total }
            return total + Int64(values.fileSize ?? 0)
        }
    }

    private func treesEqual(_ lhs: URL, _ rhs: URL) -> Bool {
        func files(_ root: URL) -> Set<String>? {
            guard let enumerator = fileManager.enumerator(at: root, includingPropertiesForKeys: [.isDirectoryKey], options: []) else { return nil }
            var result = Set<String>()
            for item in enumerator {
                guard let url = item as? URL,
                      let values = try? url.resourceValues(forKeys: [.isDirectoryKey]) else { return nil }
                if values.isDirectory == true { continue }
                guard let relative = relativePath(url, root: root) else { return nil }
                result.insert(relative)
            }
            return result
        }
        guard let left = files(lhs), let right = files(rhs), left == right else { return false }
        return left.allSatisfy { relative in
            fileManager.contentsEqual(atPath: lhs.appendingPathComponent(relative).path,
                                      andPath: rhs.appendingPathComponent(relative).path)
        }
    }

    private func relativePath(_ file: URL, root: URL) -> String? {
        let prefix = root.standardizedFileURL.path.hasSuffix("/") ? root.standardizedFileURL.path : root.standardizedFileURL.path + "/"
        let path = file.standardizedFileURL.path
        guard path.hasPrefix(prefix) else { return nil }
        return String(path.dropFirst(prefix.count))
    }
}
