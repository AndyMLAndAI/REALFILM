import Foundation
import SwiftUI
import UIKit
import Photos
import RealFilmCore

enum RFTab: Int, Hashable {
    case camera
    case library
    case archive
    case lab
}

/// Central app state managing the loaded JSON catalog, active roll, non-destructive `.rfneg` negatives,
/// development commits, regenerable scanner previews, and export pipeline.
@MainActor
final class LabStore: ObservableObject {
    @Published var selectedTab: RFTab = .camera
    @Published var appearance: AppAppearance = .system
    @Published var reduceMotionOverride = false
    @Published var catalog: ProfileCatalog
    @Published var catalogLoadError: String?

    @Published var rolls: [RollRecord] = []
    @Published var activeRollID: String = ""
    @Published var activeStockID: String = "kodak_gold_200"
    @Published var exposureIndexISO: Int = 200

    @Published var selectedFrame: FrameRecord?
    @Published var activeNegative: RFNegNegative?
    @Published var negativePreviewImage: UIImage?
    @Published var positiveScanImage: UIImage?
    @Published var thumbnailCache: [String: UIImage] = [:]
    @Published var isProcessing = false
    @Published var statusMessage: String?
    @Published var statusIsError = false

    // Development settings (mutates `.rfneg` on explicit Commit only!)
    @Published var pendingProcessID: String = "c41"
    @Published var pendingPushPullStops: Double = 0

    // Scanner settings (regenerable — NEVER mutates `.rfneg`!)
    @Published var selectedScannerID: String = "hs1800_inspired"
    @Published var scanAdjustments = ScanAdjustments()

    // Export settings
    @Published var exportFormat: ExportFormatOption = .tiff16
    @Published var attachProvenanceManifest = true
    @Published var isExporting = false
    @Published var lastExportURL: URL?

    private let storageRoot: URL
    private let rollsURL: URL
    private let negativesDir: URL
    private var previewTask: Task<Void, Never>?
    private var inFlightThumbnails: Set<String> = []

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        storageRoot = docs.appendingPathComponent("REALFILM", isDirectory: true)
        rollsURL = storageRoot.appendingPathComponent("rolls.json")
        negativesDir = storageRoot.appendingPathComponent("Negatives", isDirectory: true)

        do {
            let loaded = try ProfileCatalog.loadBundled()
            self.catalog = loaded
        } catch {
            self.catalog = ProfileCatalog(stocks: [], processes: [], scanners: [], artisticPresets: [])
            self.catalogLoadError = error.localizedDescription
        }

        bootstrapRollsAndSampleFrame()
    }

    var activeStock: FilmStockProfile? {
        catalog.stock(id: activeStockID) ?? catalog.stocks.first
    }

    var activeProcess: DevelopmentProcessProfile? {
        if let neg = activeNegative, let p = catalog.process(id: neg.manifest.processId) {
            return p
        }
        guard let st = activeStock else { return catalog.processes.first }
        return catalog.process(id: st.processId) ?? catalog.processes.first
    }

    var activeScanner: ScannerProfile? {
        catalog.scanner(id: selectedScannerID) ?? catalog.scanners.first
    }

    var activeRoll: RollRecord? {
        rolls.first { $0.id == activeRollID } ?? rolls.first
    }

    private func setStatus(_ message: String, isError: Bool = false) {
        statusMessage = message
        statusIsError = isError
    }

    private func bootstrapRollsAndSampleFrame() {
        try? FileManager.default.createDirectory(at: negativesDir, withIntermediateDirectories: true)
        if let existing = try? RollPersistence.load(from: rollsURL), !existing.isEmpty {
            rolls = existing
            activeRollID = existing.first(where: { $0.status == .loaded })?.id ?? existing[0].id
            if let f = activeRoll?.frames.last {
                loadFrame(f)
            }
            return
        }

        let rollID = "roll_014"
        let roll = RollRecord(
            id: rollID, number: 14,
            stockId: "kodak_gold_200", processId: "c41",
            exposureIndex: 200, frameCapacity: 36, status: .loaded,
            createdAtISO8601: Self.isoNow(), frames: []
        )
        rolls = [roll]
        activeRollID = rollID

        let scene = ImageBridge.makeSyntheticLinearTestScene(width: 720, height: 480)
        recordExposedFrame(
            rawData: nil, isRaw: false, fileExtension: "rfraw",
            linearRGB: scene.rgb, width: scene.width, height: scene.height,
            captureMeta: CaptureMetadata(
                lensEquivalentMM: "48mm",
                shutterSpeedLabel: "1/250",
                sensorISO: 100,
                focusMode: "AF",
                captureFormat: "Synthetic Linear Reference Plate",
                deviceModel: UIDevice.current.model,
                capturedAtISO8601: Self.isoNow()
            )
        )
    }

    /// Loads a new stock. If the active roll already contains exposed frames on another stock,
    /// starts a fresh roll rather than overwriting prior roll metadata.
    func loadStock(_ stock: FilmStockProfile, exposureIndexISO customEI: Int? = nil) {
        let ei = customEI ?? stock.nominalISO
        activeStockID = stock.id
        exposureIndexISO = ei
        pendingProcessID = stock.processId

        if let idx = rolls.firstIndex(where: { $0.id == activeRollID }) {
            if rolls[idx].frames.isEmpty {
                rolls[idx].stockId = stock.id
                rolls[idx].processId = stock.processId
                rolls[idx].exposureIndex = ei
            } else if rolls[idx].stockId != stock.id || rolls[idx].exposureIndex != ei {
                rolls[idx].status = .undeveloped
                let nextNum = (rolls.map(\.number).max() ?? 14) + 1
                let newRoll = RollRecord(
                    id: String(format: "roll_%03d_%@", nextNum, UUID().uuidString.prefix(4).lowercased()),
                    number: nextNum,
                    stockId: stock.id,
                    processId: stock.processId,
                    exposureIndex: ei,
                    frameCapacity: 36,
                    status: .loaded,
                    createdAtISO8601: Self.isoNow(),
                    frames: []
                )
                rolls.insert(newRoll, at: 0)
                activeRollID = newRoll.id
            }
            saveRolls()
        }
        setStatus("Loaded \(stock.name) (EI \(ei)).")
    }

    func archiveRoll(id: String) {
        guard let idx = rolls.firstIndex(where: { $0.id == id }) else { return }
        rolls[idx].status = .archived
        if id == activeRollID {
            if let nextLoaded = rolls.first(where: { $0.id != id && $0.status == .loaded }) {
                activeRollID = nextLoaded.id
            } else if let stock = activeStock {
                let nextNum = (rolls.map(\.number).max() ?? 14) + 1
                let newRoll = RollRecord(
                    id: String(format: "roll_%03d_%@", nextNum, UUID().uuidString.prefix(4).lowercased()),
                    number: nextNum,
                    stockId: stock.id,
                    processId: stock.processId,
                    exposureIndex: exposureIndexISO,
                    frameCapacity: 36,
                    status: .loaded,
                    createdAtISO8601: Self.isoNow(),
                    frames: []
                )
                rolls.insert(newRoll, at: 0)
                activeRollID = newRoll.id
            }
        }
        saveRolls()
        setStatus("Archived roll.")
    }

    /// Generates a downsampled contact-sheet thumbnail asynchronously with in-flight deduplication.
    func ensureThumbnail(for frame: FrameRecord) {
        if thumbnailCache[frame.id] != nil || inFlightThumbnails.contains(frame.id) { return }
        let url = negativesDir.appendingPathComponent(frame.rfnegRelativePath, isDirectory: true)
        guard let stock = catalog.stock(id: frame.stockId),
              let process = catalog.process(id: frame.processId),
              let scanner = catalog.scanner(id: frame.lastScannerId) ?? catalog.scanners.first else { return }

        inFlightThumbnails.insert(frame.id)
        Task.detached(priority: .utility) {
            let thumb: UIImage? = {
                guard let neg = try? RFNegNegative.readBundle(from: url, verifyChecksum: false) else { return nil }
                let scanned = FilmPipeline.scan(negative: neg, stock: stock, process: process, scanner: scanner, encodeSRGB: true)
                guard let full = ImageBridge.makeUIImage(fromSRGBFloat: scanned, width: neg.manifest.width, height: neg.manifest.height) else { return nil }
                return full.preparingThumbnail(of: CGSize(width: 240, height: 160)) ?? full
            }()
            await MainActor.run {
                self.inFlightThumbnails.remove(frame.id)
                if let thumb {
                    self.thumbnailCache[frame.id] = thumb
                }
            }
        }
    }

    /// Renders a live preview of the current scene through ANY catalog stock fully off the main actor.
    func renderStockPreview(for stock: FilmStockProfile, exposureIndexISO: Int) async -> UIImage? {
        guard let process = catalog.process(id: stock.processId),
              let scanner = activeScanner ?? catalog.scanners.first else { return nil }
        return await Task.detached(priority: .userInitiated) {
            let src = ImageBridge.makeSyntheticLinearTestScene(width: 480, height: 320)
            let latent = FilmPipeline.expose(linearRGB: src.rgb, width: src.width, height: src.height, stock: stock, exposureIndexISO: exposureIndexISO)
            let meta = CaptureMetadata(
                lensEquivalentMM: "48mm", shutterSpeedLabel: "1/250", sensorISO: 100,
                focusMode: "AF", captureFormat: "Preview", deviceModel: "Preview",
                capturedAtISO8601: "2026-12-30T00:00:00Z"
            )
            let neg = FilmPipeline.develop(
                latent: latent, stock: stock, process: process, pushPullStops: 0,
                grainSeed: UInt64(stock.nominalISO * 31 + 17),
                frameId: "PREVIEW", rollId: "PREVIEW", frameNumber: 0,
                captureMetadata: meta
            )
            let srgb = FilmPipeline.scan(negative: neg, stock: stock, process: process, scanner: scanner, encodeSRGB: true)
            return ImageBridge.makeUIImage(fromSRGBFloat: srgb, width: src.width, height: src.height)
        }.value
    }

    nonisolated private static func performSaveToPhotos(url: URL) async throws {
        try await PHPhotoLibrary.shared().performChanges {
            _ = PHAssetChangeRequest.creationRequestForAssetFromImage(atFileURL: url)
        }
    }

    func saveExportToPhotos(url: URL) async {
        let ext = url.pathExtension.lowercased()
        guard ["jpg", "jpeg", "tiff", "tif", "png", "heic"].contains(ext) else {
            setStatus("Photos library only accepts image files (JPEG/TIFF). Use Share for .rfneg or DNG.", isError: true)
            return
        }
        let status = await PHPhotoLibrary.requestAuthorization(for: .addOnly)
        guard status == .authorized || status == .limited else {
            setStatus("Photos add-only permission denied. Enable in iOS Settings.", isError: true)
            return
        }
        do {
            try await Self.performSaveToPhotos(url: url)
            setStatus("Saved \(url.lastPathComponent) to Photos.")
        } catch {
            setStatus("Photos save failed: \(error.localizedDescription)", isError: true)
        }
    }

    func clearThumbnailCache() {
        thumbnailCache.removeAll()
        setStatus("Cleared in-memory thumbnail cache.")
    }

    func recordExposedFrame(
        rawData: Data?,
        isRaw: Bool,
        fileExtension: String,
        linearRGB: [Float],
        width: Int,
        height: Int,
        captureMeta: CaptureMetadata
    ) {
        guard let stock = activeStock,
              let process = catalog.process(id: stock.processId),
              let rollIdx = rolls.firstIndex(where: { $0.id == activeRollID }) else { return }

        guard !rolls[rollIdx].isFull else {
            setStatus("Roll is full (36/36). Load a stock in Stocks to start a new roll.", isError: true)
            return
        }

        let roll = rolls[rollIdx]
        let fNum = roll.nextFrameNumber
        let frameID = String(format: "R%03d_F%02d_%@", roll.number, fNum, UUID().uuidString.prefix(4).lowercased())
        let relPath = "\(frameID).rfneg"
        let bundleURL = negativesDir.appendingPathComponent(relPath, isDirectory: true)
        let seed = UInt64.random(in: 1...UInt64.max)
        let origName = rawData != nil ? "\(frameID).\(fileExtension)" : nil
        let origSHA = rawData.map { PureSHA256.hexDigest($0) }
        let ei = exposureIndexISO
        let scannerID = selectedScannerID
        let nowISO = Self.isoNow()

        isProcessing = true
        Task.detached(priority: .userInitiated) {
            let latent = FilmPipeline.expose(
                linearRGB: linearRGB, width: width, height: height,
                stock: stock, exposureIndexISO: ei,
                sensorISO: captureMeta.sensorISO
            )
            // Fresh camera captures always start at nominal development (0 push/pull);
            // Darkroom edits must never silently leak into new exposures.
            let neg = FilmPipeline.develop(
                latent: latent, stock: stock, process: process,
                pushPullStops: 0, grainSeed: seed,
                frameId: frameID, rollId: roll.id, frameNumber: fNum,
                captureMetadata: captureMeta,
                originalDNGFilename: origName,
                originalDNGSHA256: origSHA,
                isRawOriginal: isRaw,
                priorHistory: [],
                timestampISO8601: nowISO
            )

            do {
                try neg.writeBundle(to: bundleURL, originalDNGData: rawData)
            } catch {
                await MainActor.run {
                    self.isProcessing = false
                    self.setStatus("Failed to save .rfneg: \(error.localizedDescription)", isError: true)
                }
                return
            }

            let record = FrameRecord(
                id: frameID,
                frameNumber: fNum,
                frameLabel: "\(fNum)A",
                rfnegRelativePath: relPath,
                stockId: stock.id,
                processId: process.id,
                pushPullStops: 0,
                grainSeedHex: neg.manifest.grainSeedHex,
                lastScannerId: scannerID,
                capturedAtISO8601: captureMeta.capturedAtISO8601,
                exposureSummary: "\(captureMeta.lensEquivalentMM) · \(captureMeta.shutterSpeedLabel) · ISO \(captureMeta.sensorISO)",
                originalDNGPreserved: isRaw && origSHA != nil
            )

            await MainActor.run {
                if let rIdx = self.rolls.firstIndex(where: { $0.id == roll.id }) {
                    self.rolls[rIdx].frames.append(record)
                    if self.rolls[rIdx].isFull {
                        self.rolls[rIdx].status = .undeveloped
                    }
                    self.saveRolls()
                }
                self.selectedFrame = record
                self.activeNegative = neg
                self.pendingProcessID = process.id
                self.pendingPushPullStops = 0
                self.isProcessing = false
                self.refreshPreviews()
            }
        }
    }

    func loadFrame(_ record: FrameRecord) {
        if activeNegative?.manifest.frameId == record.id { return }
        let url = negativesDir.appendingPathComponent(record.rfnegRelativePath, isDirectory: true)
        do {
            let neg = try RFNegNegative.readBundle(from: url, verifyChecksum: true)
            selectedFrame = record
            activeNegative = neg
            pendingProcessID = neg.manifest.processId
            pendingPushPullStops = neg.manifest.pushPullStops
            selectedScannerID = record.lastScannerId
            refreshPreviews()
        } catch {
            setStatus("Unable to verify .rfneg integrity for frame \(record.frameLabel): \(error.localizedDescription)", isError: true)
        }
    }

    func persistScannerSelection() {
        guard let frame = selectedFrame else { return }
        if let rIdx = rolls.firstIndex(where: { $0.frames.contains(where: { $0.id == frame.id }) }),
           let fIdx = rolls[rIdx].frames.firstIndex(where: { $0.id == frame.id }) {
            rolls[rIdx].frames[fIdx].lastScannerId = selectedScannerID
            selectedFrame = rolls[rIdx].frames[fIdx]
            saveRolls()
        }
    }

    /// Commits a chemical development change to `.rfneg`.
    /// Never falls back to synthetic data when an original capture exists; never swallows write errors;
    /// preserves original EI and appends to `developmentHistory`.
    func commitDevelopment() {
        guard let neg = activeNegative,
              let frame = selectedFrame,
              let stock = catalog.stock(id: neg.manifest.stockId),
              let process = catalog.process(id: pendingProcessID) else { return }

        isProcessing = true
        let bundleURL = negativesDir.appendingPathComponent(frame.rfnegRelativePath, isDirectory: true)
        let push = pendingPushPullStops
        let nowISO = Self.isoNow()
        let preservedEI = neg.manifest.exposureIndexISO ?? stock.nominalISO
        let priorHistory = neg.manifest.developmentHistory

        Task.detached(priority: .userInitiated) {
            var sourceLinear: (width: Int, height: Int, rgb: [Float])?
            if let origName = neg.manifest.originalDNGFilename {
                let origURL = bundleURL.appendingPathComponent("original").appendingPathComponent(origName)
                guard let d = try? Data(contentsOf: origURL),
                      let decoded = ImageBridge.decodeLinearFromImageData(d, maxDimension: 1200) else {
                    await MainActor.run {
                        self.isProcessing = false
                        self.setStatus("Could not re-decode original capture; .rfneg left unchanged.", isError: true)
                    }
                    return
                }
                sourceLinear = decoded
            } else {
                sourceLinear = ImageBridge.makeSyntheticLinearTestScene(width: neg.manifest.width, height: neg.manifest.height)
            }

            guard let src = sourceLinear else {
                await MainActor.run {
                    self.isProcessing = false
                    self.setStatus("Source linear buffer unavailable; .rfneg left unchanged.", isError: true)
                }
                return
            }

            let latent = FilmPipeline.expose(
                linearRGB: src.rgb, width: src.width, height: src.height,
                stock: stock, exposureIndexISO: preservedEI,
                sensorISO: neg.manifest.captureMetadata.sensorISO
            )
            let updated = FilmPipeline.develop(
                latent: latent, stock: stock, process: process,
                pushPullStops: push, grainSeed: neg.manifest.grainSeed,
                frameId: neg.manifest.frameId, rollId: neg.manifest.rollId,
                frameNumber: neg.manifest.frameNumber,
                captureMetadata: neg.manifest.captureMetadata,
                originalDNGFilename: neg.manifest.originalDNGFilename,
                originalDNGSHA256: neg.manifest.originalDNGSHA256,
                isRawOriginal: neg.manifest.isRawOriginal ?? false,
                priorHistory: priorHistory,
                timestampISO8601: nowISO
            )

            do {
                try updated.writeBundle(to: bundleURL)
            } catch {
                await MainActor.run {
                    self.isProcessing = false
                    self.setStatus("Failed to commit .rfneg: \(error.localizedDescription)", isError: true)
                }
                return
            }

            await MainActor.run {
                self.activeNegative = updated
                if let rIdx = self.rolls.firstIndex(where: { $0.id == neg.manifest.rollId }),
                   let fIdx = self.rolls[rIdx].frames.firstIndex(where: { $0.id == frame.id }) {
                    self.rolls[rIdx].frames[fIdx].processId = process.id
                    self.rolls[rIdx].frames[fIdx].pushPullStops = push
                    self.selectedFrame = self.rolls[rIdx].frames[fIdx]
                    self.saveRolls()
                }
                self.setStatus("Committed \(process.name) (\(push >= 0 ? "+" : "")\(String(format: "%.0f", push))) to .rfneg.")
                self.isProcessing = false
                self.refreshPreviews()
            }
        }
    }

    /// Cancels any stale in-flight preview scan so rapid slider changes never race out of order.
    func refreshPreviews() {
        guard let neg = activeNegative,
              let stock = catalog.stock(id: neg.manifest.stockId),
              let process = catalog.process(id: neg.manifest.processId),
              let scanner = catalog.scanner(id: selectedScannerID) else { return }

        previewTask?.cancel()
        let adj = scanAdjustments
        isProcessing = true

        previewTask = Task.detached(priority: .userInitiated) {
            let negVis = FilmPipeline.renderNegativeLightTable(negative: neg, encodeSRGB: true)
            if Task.isCancelled { return }
            let posVis = FilmPipeline.scan(negative: neg, stock: stock, process: process, scanner: scanner, adjustments: adj, encodeSRGB: true)
            if Task.isCancelled { return }
            let negImg = ImageBridge.makeUIImage(fromSRGBFloat: negVis, width: neg.manifest.width, height: neg.manifest.height)
            let posImg = ImageBridge.makeUIImage(fromSRGBFloat: posVis, width: neg.manifest.width, height: neg.manifest.height, addRebateBorder: adj.includeRebateBorder)
            if Task.isCancelled { return }

            await MainActor.run {
                self.negativePreviewImage = negImg
                self.positiveScanImage = posImg
                if let fid = self.selectedFrame?.id, let posImg, !adj.includeRebateBorder {
                    self.thumbnailCache[fid] = posImg.preparingThumbnail(of: CGSize(width: 240, height: 160)) ?? posImg
                }
                self.isProcessing = false
            }
        }
    }

    func exportCurrentFrame() async {
        guard let neg = activeNegative,
              let frame = selectedFrame,
              let stock = catalog.stock(id: neg.manifest.stockId),
              let process = catalog.process(id: neg.manifest.processId),
              let scanner = catalog.scanner(id: selectedScannerID) else { return }

        isExporting = true
        lastExportURL = nil
        let exportsDir = storageRoot.appendingPathComponent("Exports", isDirectory: true)
        let format = exportFormat
        let adj = scanAdjustments
        let attachManifest = attachProvenanceManifest
        let negURL = negativesDir.appendingPathComponent(frame.rfnegRelativePath)
        let nowISO = Self.isoNow()

        let result: Result<URL, Error> = await Task.detached(priority: .userInitiated) {
            do {
                try FileManager.default.createDirectory(at: exportsDir, withIntermediateDirectories: true)
                let baseName = "\(frame.id)_\(scanner.id)"
                let outURL = exportsDir.appendingPathComponent("\(baseName).\(format.fileExtension)")

                switch format {
                case .tiff16:
                    let lin = FilmPipeline.scan(negative: neg, stock: stock, process: process, scanner: scanner, adjustments: adj, encodeSRGB: false)
                    guard let data = ImageBridge.encode16BitLinearTIFF(linearRGB: lin, width: neg.manifest.width, height: neg.manifest.height) else {
                        throw NSError(domain: "com.realfilm.export", code: -1, userInfo: [NSLocalizedDescriptionKey: "Failed to encode 16-bit linear TIFF."])
                    }
                    try data.write(to: outURL, options: .atomic)
                case .jpeg:
                    let srgb = FilmPipeline.scan(negative: neg, stock: stock, process: process, scanner: scanner, adjustments: adj, encodeSRGB: true)
                    guard let img = ImageBridge.makeUIImage(fromSRGBFloat: srgb, width: neg.manifest.width, height: neg.manifest.height, addRebateBorder: adj.includeRebateBorder),
                          let data = img.jpegData(compressionQuality: 0.94) else {
                        throw NSError(domain: "com.realfilm.export", code: -2, userInfo: [NSLocalizedDescriptionKey: "Failed to encode JPEG."])
                    }
                    try data.write(to: outURL, options: .atomic)
                case .dngCopy:
                    guard let name = neg.manifest.originalDNGFilename else {
                        throw NSError(domain: "com.realfilm.export", code: -3, userInfo: [NSLocalizedDescriptionKey: "No original camera capture file is attached to this synthetic reference frame."])
                    }
                    let origURL = negURL.appendingPathComponent("original").appendingPathComponent(name)
                    guard FileManager.default.fileExists(atPath: origURL.path) else {
                        throw NSError(domain: "com.realfilm.export", code: -4, userInfo: [NSLocalizedDescriptionKey: "Original capture file missing on disk."])
                    }
                    let d = try Data(contentsOf: origURL)
                    let ext = (name as NSString).pathExtension
                    let copyURL = exportsDir.appendingPathComponent("\(baseName).\(ext.isEmpty ? "dng" : ext)")
                    try d.write(to: copyURL, options: .atomic)
                    if attachManifest {
                        let manifest = FilmPipeline.makeExportManifest(negative: neg, stock: stock, scanner: scanner, adjustments: adj, exportedAtISO8601: nowISO)
                        let enc = JSONEncoder()
                        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                        try enc.encode(manifest).write(to: exportsDir.appendingPathComponent("\(baseName)_provenance.json"), options: .atomic)
                    }
                    return .success(copyURL)
                case .rfnegBundle:
                    if FileManager.default.fileExists(atPath: outURL.path) {
                        try FileManager.default.removeItem(at: outURL)
                    }
                    try FileManager.default.copyItem(at: negURL, to: outURL)
                }

                if attachManifest {
                    let manifest = FilmPipeline.makeExportManifest(negative: neg, stock: stock, scanner: scanner, adjustments: adj, exportedAtISO8601: nowISO)
                    let enc = JSONEncoder()
                    enc.outputFormatting = [.prettyPrinted, .sortedKeys]
                    try enc.encode(manifest).write(to: exportsDir.appendingPathComponent("\(baseName)_provenance.json"), options: .atomic)
                }
                return .success(outURL)
            } catch {
                return .failure(error)
            }
        }.value

        switch result {
        case .success(let url):
            lastExportURL = url
            setStatus("Exported \(url.lastPathComponent) — original .rfneg untouched.")
        case .failure(let error):
            setStatus("Export failed: \(error.localizedDescription)", isError: true)
        }
        isExporting = false
    }

    func estimatedNegativeStorageBytes() -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: negativesDir, includingPropertiesForKeys: [.fileSizeKey]) else { return 0 }
        var total: Int64 = 0
        for case let url as URL in enumerator {
            if let size = try? url.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    private func saveRolls() {
        try? RollPersistence.save(rolls, to: rollsURL)
    }

    private static func isoNow() -> String {
        ISO8601DateFormatter().string(from: Date())
    }
}
