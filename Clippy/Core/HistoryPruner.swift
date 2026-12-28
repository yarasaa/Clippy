//
//  HistoryPruner.swift
//  Clippy
//
//  Removes old history items from CoreData (and their on-disk image
//  files) once the user-configured limit is exceeded. Protected
//  categories — pinned, starred, snippets, encrypted — are NEVER
//  pruned regardless of age: those are items the user explicitly
//  marked as "keep". Plain history beyond the cap is hard-deleted
//  along with any image files it references, so the
//  `Application Support/Clippy/Images/` folder doesn't grow forever.
//

import CoreData
import Foundation

/// Removes old history items from CoreData (and their on-disk image
/// files) once per-type user-configured limits are exceeded.
///
/// Scheduling is main-actor isolated. Counts, fetches, saves and file
/// deletion run on the private Core Data queue. The main actor waits only
/// for the final save so an unsaved lock cannot race the deletion.
final class HistoryPruner: @unchecked Sendable {
    static let shared = HistoryPruner()

    struct Limits: Sendable {
        let textLimit: Int
        let imageLimit: Int
        let isEnabled: Bool
    }

    private let persistence: PersistenceController
    private let fileManager = FileManager.default
    private let imageDirectory: URL?
    private let idleDelay: Duration
    private let readLimits: @MainActor () -> Limits

    @MainActor private var insertsSinceLastPrune = 0
    @MainActor private var pendingPrune: Task<Void, Never>?
    private let pruneEveryNInserts = 25

    // Keep the private context exclusive through the final main-actor
    // validation, including when a manual and automatic sweep overlap.
    @MainActor private var activeSweep: Task<PruneResult, Never>?
    @MainActor private lazy var pruneContext: NSManagedObjectContext = {
        let context = persistence.newBackgroundContext()
        context.mergePolicy = NSErrorMergePolicy
        return context
    }()

    init(persistence: PersistenceController = .shared, imageDirectory: URL? = nil,
         idleDelay: Duration = .seconds(10),
         readLimits: @escaping @MainActor () -> Limits = {
             let settings = SettingsManager.shared
             return Limits(textLimit: settings.historyTextLimit,
                           imageLimit: settings.historyImageLimit,
                           isEnabled: settings.enableHistoryAutoPrune)
         }) {
        self.persistence = persistence
        self.imageDirectory = imageDirectory
        self.idleDelay = idleDelay
        self.readLimits = readLimits
    }

    /// Count committed inserts, even if a single save batched several.
    /// During a burst sweep every 25 items. Once copying stops, check
    /// the last partial batch with one cancellable, one-shot delay.
    @MainActor
    @discardableResult
    func notifyInsert(count: Int) -> Task<Void, Never>? {
        guard count > 0 else { return nil }
        pendingPrune?.cancel()
        guard readLimits().isEnabled else {
            pendingPrune = nil
            insertsSinceLastPrune = 0
            return nil
        }

        insertsSinceLastPrune += count
        let delay = insertsSinceLastPrune >= pruneEveryNInserts ? Duration.zero : idleDelay
        let task = Task(priority: .utility) { [weak self] in
            if delay > .zero {
                do { try await Task.sleep(for: delay) } catch { return }
            }
            guard let self, !Task.isCancelled else { return }
            self.pendingPrune = nil
            await self.pruneAutomatically()
        }
        pendingPrune = task
        return task
    }

    /// Used on launch and after inserts. Recheck the toggle when a delayed
    /// job fires so turning off automatic pruning takes effect immediately.
    @MainActor
    @discardableResult
    func pruneAutomatically() async -> PruneResult {
        await prune(manual: false)
    }

    /// Only an explicit "Clean now" command bypasses the automatic toggle.
    @MainActor
    func pruneNow() async -> PruneResult {
        await prune(manual: true)
    }

    /// Public read for the settings UI to show a "Current: X items,
    /// Y MB images" summary without running an actual prune.
    func currentStats() async -> HistoryStats {
        let context = persistence.newBackgroundContext()
        return await context.perform {
            let total = (try? context.count(for: ClipboardItemEntity.fetchRequest())) ?? 0

            let historyRequest = ClipboardItemEntity.fetchRequest()
            historyRequest.predicate = self.historyPredicate
            let historyCount = (try? context.count(for: historyRequest)) ?? 0

            let imagesDir = self.imagesDirectory()
            let imagesBytes = self.directorySize(at: imagesDir)
            return HistoryStats(
                totalItems: total,
                historyItems: historyCount,
                imageBytesOnDisk: imagesBytes
            )
        }
    }

    // MARK: - Implementation

    private var historyPredicate: NSPredicate { ClipboardItemEntity.prunablePredicate }

    @MainActor
    private func prune(manual: Bool) async -> PruneResult {
        pendingPrune?.cancel()
        pendingPrune = nil
        insertsSinceLastPrune = 0
        while let activeSweep { _ = await activeSweep.value }
        let task = Task {
            defer { self.activeSweep = nil }
            return await self.runSweep(manual: manual)
        }
        activeSweep = task
        return await task.value
    }

    @MainActor
    private func pendingProtections() -> Set<UUID> {
        Set(persistence.container.viewContext.updatedObjects.compactMap { object -> UUID? in
            guard let item = object as? ClipboardItemEntity,
                  ClipboardItemEntity.protectedPredicate.evaluate(with: item) else { return nil }
            return item.id
        })
    }

    @MainActor
    private func runSweep(manual: Bool) async -> PruneResult {
        let context = pruneContext
        while true {
            let limits = readLimits()
            guard manual || limits.isEnabled else { return .skippedDisabled }
            let pendingIDs = pendingProtections()
            do {
                let batch = try await context.perform { [self] in
                    try prepareDeletions(in: context, limits: limits, pendingIDs: pendingIDs)
                }
                guard batch.deleted > 0 else { return .noWorkNeeded(currentCount: batch.remaining) }

                // A pin, star, lock or snippet may still be waiting for the
                // debounced view-context save. Recalculate rather than deleting
                // a newly protected row or its file. Saved edits are also
                // guarded by NSErrorMergePolicy on the private context.
                let latest = readLimits()
                guard (manual || latest.isEnabled), latest.textLimit == limits.textLimit,
                      latest.imageLimit == limits.imageLimit, pendingProtections().isSubset(of: pendingIDs) else {
                    await context.perform { context.reset() }
                    continue
                }
                // Do not suspend between checking the view context and the
                // commit. Only the private context saves. It never calls back
                // into the main queue synchronously.
                try context.performAndWait { try context.save() }
                let freed = await context.perform { [self] in
                    context.reset()
                    return deleteImageFiles(paths: batch.paths)
                }
                return .pruned(deletedCount: batch.deleted, bytesFreed: freed, remaining: batch.remaining)
            } catch {
                await context.perform { context.reset() }
                return .failed(error)
            }
        }
    }

    private func prepareDeletions(in context: NSManagedObjectContext, limits: Limits, pendingIDs: Set<UUID>)
        throws -> (deleted: Int, remaining: Int, paths: [String]) {
        var deletedCount = 0
        var remaining = 0
        var imagePaths: [String] = []
        for (type, limit) in [("text", limits.textLimit), ("image", limits.imageLimit)] {
            let request = ClipboardItemEntity.fetchRequest()
            var predicates = [
                self.historyPredicate,
                NSPredicate(format: "contentType == %@", type)
            ]
            if !pendingIDs.isEmpty {
                predicates.append(NSPredicate(format: "NOT (id IN %@)", Array(pendingIDs)))
            }
            request.predicate = NSCompoundPredicate(andPredicateWithSubpredicates: predicates)
            // Never materialize the retained history. On a typical
            // under-limit pass these two counts are all we need.
            let count = try context.count(for: request)
            remaining += count
            guard count > limit else { continue }

            request.sortDescriptors = [NSSortDescriptor(keyPath: \ClipboardItemEntity.date, ascending: false)]
            request.fetchOffset = limit
            request.fetchLimit = count - limit
            // Only the image rows need values (for their paths).
            request.includesPropertyValues = type == "image"
            let overflow = try context.fetch(request)
            for item in overflow {
                if type == "image", let path = item.content, !path.isEmpty {
                    imagePaths.append(path)
                }
                context.delete(item)
            }
            remaining -= overflow.count
            deletedCount += overflow.count
        }
        context.processPendingChanges()
        return (deletedCount, remaining, imagePaths)
    }

    /// Delete image files from `Application Support/Clippy/Images/`.
    /// Returns the total bytes freed (best-effort — files that fail
    /// to delete are silently skipped; not worth surfacing per-file).
    @discardableResult
    private func deleteImageFiles(paths: [String]) -> Int64 {
        let imagesDir = imagesDirectory()
        guard fileManager.fileExists(atPath: imagesDir.path) else { return 0 }

        var freed: Int64 = 0
        for path in paths {
            let fileURL = imagesDir.appendingPathComponent(path)
            if let attrs = try? fileManager.attributesOfItem(atPath: fileURL.path),
               let size = attrs[.size] as? Int64 {
                freed += size
            }
            try? fileManager.removeItem(at: fileURL)
        }
        return freed
    }

    /// Where the disk space actually went, per category.
    ///
    /// The split that matters is prunable vs protected. Automatic pruning
    /// deliberately never touches pinned, starred, snippet or locked
    /// items — and "Clear Everything" deliberately won't either. So the
    /// protected bucket is the only part of Clippy that grows without any
    /// ceiling at all, and the only honest thing to do about that is show
    /// it to the person who created it.
    func storageBreakdown() async -> StorageBreakdown {
        let orphans = try? await orphanedImages()
        let context = persistence.newBackgroundContext()
        let imagesDir = imagesDirectory()

        return await context.perform { [self] in
            func bucket(_ predicate: NSPredicate, images: Bool) -> StorageBreakdown.Bucket {
                let request = NSFetchRequest<NSDictionary>(entityName: "ClipboardItemEntity")
                request.predicate = predicate
                request.resultType = .dictionaryResultType
                request.propertiesToFetch = ["content"]
                guard let rows = try? context.fetch(request) else {
                    return StorageBreakdown.Bucket(count: 0, bytes: 0)
                }
                var bytes: Int64 = 0
                for row in rows {
                    guard let content = row["content"] as? String else { continue }
                    if images {
                        // The row holds a filename; the weight is the file.
                        let url = imagesDir.appendingPathComponent(content)
                        bytes += (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize)
                            .map(Int64.init) ?? 0
                    } else {
                        bytes += Int64(content.utf8.count)
                    }
                }
                return StorageBreakdown.Bucket(count: rows.count, bytes: bytes)
            }

            let text = NSPredicate(format: "contentType != 'image'")
            let image = NSPredicate(format: "contentType == 'image'")
            let unprotected = self.historyPredicate
            let protected = NSCompoundPredicate(notPredicateWithSubpredicate: self.historyPredicate)

            func and(_ a: NSPredicate, _ b: NSPredicate) -> NSPredicate {
                NSCompoundPredicate(andPredicateWithSubpredicates: [a, b])
            }

            return StorageBreakdown(
                prunableText:    bucket(and(text, unprotected),  images: false),
                prunableImages:  bucket(and(image, unprotected), images: true),
                protectedText:   bucket(and(text, protected),    images: false),
                protectedImages: bucket(and(image, protected),   images: true),
                orphanFiles:     orphans.map { StorageBreakdown.Bucket(count: $0.count, bytes: $0.reduce(0) { $0 + $1.bytes }) },
                databaseBytes:   self.databaseBytes()
            )
        }
    }

    /// The store plus its write-ahead log and shared-memory file. The WAL
    /// is routinely larger than the database itself and is just as real on
    /// disk, so reporting only `.sqlite` would understate things.
    private func databaseBytes() -> Int64 {
        guard let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first else { return 0 }
        let base = appSupport.appendingPathComponent("Clippy")
        return ["Clippy.sqlite", "Clippy.sqlite-wal", "Clippy.sqlite-shm"].reduce(0) { total, name in
            let url = base.appendingPathComponent(name)
            let size = (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            return total + size
        }
    }

    // MARK: - Images kept out of sight

    /// Every image item, whether or not a tab is showing it.
    ///
    /// Turning off the Images tab stops new screenshots being saved, but
    /// it does nothing about the ones already stored: no tab lists them,
    /// so they can't be selected or deleted, and automatic pruning never
    /// reaches them either — with nothing new arriving the count never
    /// crosses the limit, so the cap that would have evicted them is
    /// never hit. They just sit there. This is what lets Settings say so.
    func imageItemStats() async -> (count: Int, protectedCount: Int, bytes: Int64) {
        let context = persistence.newBackgroundContext()
        let imagesDir = imagesDirectory()

        return await context.perform {
            let request = NSFetchRequest<ClipboardItemEntity>(entityName: "ClipboardItemEntity")
            request.predicate = NSPredicate(format: "contentType == 'image'")
            guard let items = try? context.fetch(request) else { return (0, 0, 0) }

            var bytes: Int64 = 0
            var protectedCount = 0
            for item in items {
                if ClipboardItemEntity.protectedPredicate.evaluate(with: item) { protectedCount += 1 }
                guard let path = item.content else { continue }
                let url = imagesDir.appendingPathComponent(path)
                bytes += (try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize).map(Int64.init) ?? 0
            }
            return (items.count, protectedCount, bytes)
        }
    }

    /// Delete every image item and its file.
    ///
    /// Unlike pruning and Clear Everything, this does remove pinned,
    /// starred and locked images. That looks like a contradiction and
    /// isn't: those two are bulk sweeps where protection means "don't
    /// take this without me saying so", and this is the user saying so —
    /// a targeted, confirmed action on exactly the images they just asked
    /// about. The confirmation names how many are protected.
    func deleteAllImages() async -> (count: Int, bytesFreed: Int64) {
        let context = persistence.newBackgroundContext()

        return await context.perform { [self] in
            let request = NSFetchRequest<ClipboardItemEntity>(entityName: "ClipboardItemEntity")
            request.predicate = NSPredicate(format: "contentType == 'image'")
            guard let items = try? context.fetch(request), !items.isEmpty else { return (0, 0) }

            var paths: [String] = []
            for item in items {
                if let path = item.content, !path.isEmpty { paths.append(path) }
                context.delete(item)
            }
            do {
                try context.save()
            } catch {
                NSLog("[Clippy] Could not delete stored images: \(error.localizedDescription)")
                return (0, 0)
            }
            let freed = self.deleteImageFiles(paths: paths)
            return (items.count, freed)
        }
    }

    // MARK: - Orphans

    /// Delete image files in `Images/` that no row refers to any more.
    ///
    /// Nothing did this before. `deleteImageFiles(paths:)` only removes
    /// the files belonging to rows it just deleted, so a crash between
    /// writing the file and saving the row, a failed delete, or a store
    /// reset left the file behind forever — invisible in the app and
    /// counted by nothing. A comment in AppDelegate claimed launch
    /// pruning cleared these. It did not.
    ///
    /// Deliberately not called automatically. Reading the whole directory
    /// and every image row is real work, and a file that looks orphaned
    /// during some future half-finished write should not be deleted out
    /// from under it. This runs when the user asks, from Settings.
    func reapOrphanedImages() async throws -> (count: Int, bytesFreed: Int64) {
        let files = try await orphanedImages()
        var freed: Int64 = 0
        for file in files {
            try fileManager.removeItem(at: file.url)
            freed += file.bytes
        }
        return (files.count, freed)
    }

    /// Snapshot files first. Newly written images may not have a row yet.
    /// A failed lookup must propagate before any file can be removed.
    private func orphanedImages() async throws -> [(url: URL, bytes: Int64)] {
        try await Self.orphanedImages(in: imagesDirectory(), references: referencedImagePaths)
    }

    static func orphanedImages(in directory: URL, references: () async throws -> Set<String>) async throws
        -> [(url: URL, bytes: Int64)] {
        let fileManager = FileManager.default
        guard fileManager.fileExists(atPath: directory.path) else { return [] }
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .contentModificationDateKey, .fileSizeKey]
        let cutoff = Date().addingTimeInterval(-60)
        let files = try fileManager.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: Array(keys), options: .skipsHiddenFiles
        )

        let referenced = try await references()
        return try files.compactMap { file in
            guard !referenced.contains(file.lastPathComponent) else { return nil }
            let values = try file.resourceValues(forKeys: keys)
            guard values.isRegularFile == true,
                  let modified = values.contentModificationDate, modified < cutoff else { return nil }
            return (file, Int64(values.fileSize ?? 0))
        }
    }

    private func referencedImagePaths() async throws -> Set<String> {
        // Include unsaved changes on both sides of the store snapshot. An
        // insert could be saved while the background fetch is running.
        let viewContext = persistence.container.viewContext
        func pendingPaths() async -> [String] {
            await viewContext.perform {
                viewContext.insertedObjects.union(viewContext.updatedObjects).compactMap { object -> String? in
                    guard let item = object as? ClipboardItemEntity, item.contentType == "image" else { return nil }
                    return item.content
                }
            }
        }
        var referenced = Set(await pendingPaths())
        let context = persistence.newBackgroundContext()
        let persisted = try await context.perform {
            let request = NSFetchRequest<NSDictionary>(entityName: "ClipboardItemEntity")
            request.predicate = NSPredicate(format: "contentType == 'image'")
            request.resultType = .dictionaryResultType
            request.propertiesToFetch = ["content"]
            return try context.fetch(request).compactMap { $0["content"] as? String }
        }
        referenced.formUnion(persisted)
        referenced.formUnion(await pendingPaths())
        return referenced
    }

    private func imagesDirectory() -> URL {
        if let imageDirectory { return imageDirectory }
        let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return appSupport.appendingPathComponent("Clippy/Images", isDirectory: true)
    }

    private func directorySize(at url: URL) -> Int64 {
        guard let enumerator = fileManager.enumerator(at: url,
                                                      includingPropertiesForKeys: [.fileSizeKey],
                                                      options: [.skipsHiddenFiles]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }
}

// MARK: - Result types

enum PruneResult {
    case pruned(deletedCount: Int, bytesFreed: Int64, remaining: Int)
    case noWorkNeeded(currentCount: Int)
    case skippedDisabled
    case failed(Error)
}

struct HistoryStats {
    let totalItems: Int        // every CoreData row
    let historyItems: Int      // rows subject to pruning
    let imageBytesOnDisk: Int64

    var imagesFormatted: String {
        ByteCountFormatter.string(fromByteCount: imageBytesOnDisk, countStyle: .file)
    }
}

/// A per-category view of what Clippy is keeping on disk.
struct StorageBreakdown {
    struct Bucket {
        let count: Int
        let bytes: Int64
        var isEmpty: Bool { count == 0 }
        var formatted: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
    }

    /// Subject to automatic pruning — bounded by the history limits.
    let prunableText: Bucket
    let prunableImages: Bucket

    /// Pinned, starred, snippets and locked items. Nothing trims these,
    /// by design. This is the bucket that can grow forever.
    let protectedText: Bucket
    let protectedImages: Bucket

    /// Image files on disk that no row refers to. Pure waste.
    let orphanFiles: Bucket?

    let databaseBytes: Int64

    var protectedBytes: Int64 { protectedText.bytes + protectedImages.bytes }
    var protectedCount: Int { protectedText.count + protectedImages.count }

    var databaseFormatted: String {
        ByteCountFormatter.string(fromByteCount: databaseBytes, countStyle: .file)
    }

    /// What removing Clippy would actually free: the store plus every
    /// image file, orphans included.
    var totalFormatted: String {
        let images = prunableImages.bytes + protectedImages.bytes + (orphanFiles?.bytes ?? 0)
        return ByteCountFormatter.string(fromByteCount: databaseBytes + images, countStyle: .file)
    }
}
