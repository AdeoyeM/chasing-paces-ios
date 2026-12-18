import Foundation
import Observation

@MainActor
@Observable
final class RunHistoryStore {
    private(set) var runs: [RunRecord] = []

    @ObservationIgnored private let fileURL: URL

    init(fileURL: URL = RunHistoryStore.defaultFileURL) {
        self.fileURL = fileURL
        if let data = try? Data(contentsOf: fileURL),
           let saved = try? APIClient.decoder.decode([RunRecord].self, from: data) {
            runs = saved
        }
    }

    nonisolated static var defaultFileURL: URL {
        let folder = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder.appendingPathComponent("runs.json")
    }

    func add(_ run: RunRecord) {
        var run = run
        run.needsUpload = true
        setRuns(runs + [run])
    }

    func delete(_ run: RunRecord, api: APIClient?) async {
        setRuns(runs.filter { $0.id != run.id })
        if let api, !run.needsUpload {
            try? await api.send("DELETE", "api/runs/\(run.id.uuidString.lowercased())")
        }
    }

    func sync(api: APIClient) async {
        for run in runs where run.needsUpload {
            // Sending the run's own id makes a retry after a dropped connection harmless.
            if (try? await api.send("POST", "api/runs", body: run) as RunResponse) != nil {
                markUploaded(run.id)
            }
        }
        guard let remote = try? await (api.get("api/runs") as RunsResponse).runs else { return }
        setRuns(Self.merge(remote: remote, local: runs))
    }

    static func merge(remote: [RunRecord], local: [RunRecord]) -> [RunRecord] {
        let remoteIDs = Set(remote.map(\.id))
        return remote + local.filter { $0.needsUpload && !remoteIDs.contains($0.id) }
    }

    /// On sign out: runs saved to the account leave the device, unsent ones stay.
    func removeSyncedRuns() {
        setRuns(runs.filter(\.needsUpload))
    }

    private func markUploaded(_ id: UUID) {
        guard let index = runs.firstIndex(where: { $0.id == id }) else { return }
        runs[index].needsUpload = false
        save()
    }

    private func setRuns(_ newRuns: [RunRecord]) {
        runs = newRuns.sorted { $0.startedAt > $1.startedAt }
        save()
    }

    private func save() {
        try? APIClient.encoder.encode(runs).write(to: fileURL, options: .atomic)
    }
}
