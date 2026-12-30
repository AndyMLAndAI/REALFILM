import Foundation

public enum CatalogError: Error, LocalizedError {
    case profilesDirectoryNotFound
    case missingReference(String)
    case invalidProfile(file: String, reason: String)

    public var errorDescription: String? {
        switch self {
        case .profilesDirectoryNotFound:
            return "REALFILM JSON profiles directory could not be located in bundle."
        case .missingReference(let detail):
            return "Profile catalog reference error: \(detail)"
        case .invalidProfile(let file, let reason):
            return "Invalid profile '\(file)': \(reason)"
        }
    }
}

/// Loads all film stocks, development processes, scanner profiles, and artistic presets strictly from JSON.
public final class ProfileCatalog: Sendable {
    public let stocks: [FilmStockProfile]
    public let processes: [DevelopmentProcessProfile]
    public let scanners: [ScannerProfile]
    public let artisticPresets: [ArtisticPresetProfile]

    private let stocksByID: [String: FilmStockProfile]
    private let processesByID: [String: DevelopmentProcessProfile]
    private let scannersByID: [String: ScannerProfile]

    public static func loadBundled() throws -> ProfileCatalog {
        guard let url = Bundle.module.url(forResource: "Profiles", withExtension: nil) else {
            throw CatalogError.profilesDirectoryNotFound
        }
        return try load(from: url)
    }

    public static func load(from rootURL: URL) throws -> ProfileCatalog {
        let fm = FileManager.default
        let decoder = JSONDecoder()

        func loadDir<T: Decodable>(_ sub: String, as type: T.Type) throws -> [T] {
            let dir = rootURL.appendingPathComponent(sub, isDirectory: true)
            let files = try fm.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)
                .filter { $0.pathExtension.lowercased() == "json" }
                .sorted { $0.lastPathComponent < $1.lastPathComponent }
            return try files.map { file in
                let data = try Data(contentsOf: file)
                do {
                    return try decoder.decode(T.self, from: data)
                } catch {
                    throw CatalogError.invalidProfile(file: file.lastPathComponent, reason: error.localizedDescription)
                }
            }
        }

        let loadedProcesses = try loadDir("processes", as: DevelopmentProcessProfile.self)
        let loadedScanners = try loadDir("scanners", as: ScannerProfile.self)
        let loadedStocks = try loadDir("stocks", as: FilmStockProfile.self)
            .sorted { $0.catalogOrder < $1.catalogOrder }
        let loadedPresets = try loadDir("artistic_presets", as: ArtisticPresetProfile.self)

        let processIDs = Set(loadedProcesses.map(\.id))
        for st in loadedStocks {
            if !processIDs.contains(st.processId) {
                throw CatalogError.missingReference("Stock '\(st.id)' references unknown process '\(st.processId)'")
            }
        }
        for pr in loadedPresets {
            if pr.isFilmStock {
                throw CatalogError.invalidProfile(file: pr.id, reason: "Artistic preset must declare isFilmStock: false")
            }
        }

        return ProfileCatalog(
            stocks: loadedStocks,
            processes: loadedProcesses,
            scanners: loadedScanners,
            artisticPresets: loadedPresets
        )
    }

    public init(
        stocks: [FilmStockProfile],
        processes: [DevelopmentProcessProfile],
        scanners: [ScannerProfile],
        artisticPresets: [ArtisticPresetProfile]
    ) {
        self.stocks = stocks
        self.processes = processes
        self.scanners = scanners
        self.artisticPresets = artisticPresets
        self.stocksByID = Dictionary(uniqueKeysWithValues: stocks.map { ($0.id, $0) })
        self.processesByID = Dictionary(uniqueKeysWithValues: processes.map { ($0.id, $0) })
        self.scannersByID = Dictionary(uniqueKeysWithValues: scanners.map { ($0.id, $0) })
    }

    public func stock(id: String) -> FilmStockProfile? { stocksByID[id] }
    public func process(id: String) -> DevelopmentProcessProfile? { processesByID[id] }
    public func scanner(id: String) -> ScannerProfile? { scannersByID[id] }

    public var coreCatalogStocks: [FilmStockProfile] {
        stocks.filter { !$0.isExtra }
    }

    public var extraStocks: [FilmStockProfile] {
        stocks.filter(\.isExtra)
    }

    public func stocks(forProcessID processId: String?) -> [FilmStockProfile] {
        guard let pid = processId else { return stocks }
        return stocks.filter { $0.processId == pid }
    }
}
