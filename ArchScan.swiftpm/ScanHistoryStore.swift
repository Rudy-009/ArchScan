import Foundation

@MainActor
class ScanHistoryStore: ObservableObject {
    @Published var savedResults: [SavedScanResult] = []

    private static var fileURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("scan_history.json")
    }

    init() {
        load()
    }

    func save(_ result: BilateralResult) {
        let entry = SavedScanResult(id: UUID(), date: Date(), result: result)
        savedResults.insert(entry, at: 0)
        persist()
    }

    func delete(id: UUID) {
        savedResults.removeAll { $0.id == id }
        persist()
    }

    // MARK: - Private

    private func load() {
        let url = Self.fileURL
        guard FileManager.default.fileExists(atPath: url.path) else { return }
        do {
            let data = try Data(contentsOf: url)
            savedResults = try JSONDecoder().decode([SavedScanResult].self, from: data)
        } catch {
            savedResults = []
        }
    }

    private func persist() {
        do {
            let data = try JSONEncoder().encode(savedResults)
            try data.write(to: Self.fileURL, options: .atomic)
        } catch {
            // Silently fail — offline app, no crash
        }
    }
}
