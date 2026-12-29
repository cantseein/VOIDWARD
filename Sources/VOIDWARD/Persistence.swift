import Foundation

extension Session {
    func save() {
        guard canSave else { return }
        archive.prefs = prefs
        if let g = simulation.snapshot() {
            applySnapshot(g)
            archive.runs[g.mission.title] = g.finished ? nil : g
        }
        let frozen = archive
        writer.async { [file,weak self] in
            do {
                try FileManager.default.createDirectory(at:file.deletingLastPathComponent(),withIntermediateDirectories:true)
                try JSONEncoder().encode(frozen).write(to:file,options:.atomic)
            } catch {
                DispatchQueue.main.async { [weak self] in self?.saveError = "Could not save progress. Check storage and permissions." }
            }
        }
    }
    func flushSaves() { writer.sync {} }
}
