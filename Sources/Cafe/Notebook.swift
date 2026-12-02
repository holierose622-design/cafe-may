import AppKit

struct PhaseNote: Codable, Identifiable {
    var id = UUID()
    let phase: String
    let text: String
    let task: String
    let alarm: Date?
}
struct SessionFolder: Codable, Identifiable {
    var id = UUID()
    let name: String
    let created: Date
    var notes: [PhaseNote]
}

struct Notebook {
    let root: URL

    private func directory(_ folder:SessionFolder)->URL {
        let safe = folder.name.components(separatedBy:CharacterSet(charactersIn:"/:").union(.controlCharacters))
            .joined(separator:"-").trimmingCharacters(in:CharacterSet(charactersIn:". "))
        return root.appendingPathComponent(String((safe.isEmpty ? "Phiên học" : safe).prefix(48)) + " — " + folder.id.uuidString)
    }
    func delete(_ folder:SessionFolder) throws {
        try FileManager.default.removeItem(at:directory(folder))
    }
    func archive(_ folder:SessionFolder) throws {
        let dir=directory(folder)
        try FileManager.default.createDirectory(at:dir,withIntermediateDirectories:true)
        try JSONEncoder().encode(folder).write(to:dir.appendingPathComponent("notes.json"),options:.atomic)
    }

    func folders() throws -> [SessionFolder] {
        guard FileManager.default.fileExists(atPath:root.path) else {return []}
        let dirs = try FileManager.default.contentsOfDirectory(at:root,includingPropertiesForKeys:nil,options:.skipsHiddenFiles)
        return try dirs.compactMap { dir in
            let file=dir.appendingPathComponent("notes.json")
            guard FileManager.default.fileExists(atPath:file.path) else {return nil}
            return try JSONDecoder().decode(SessionFolder.self,from:Data(contentsOf:file))
        }.sorted { $0.created > $1.created }
    }
}

/// Wall-clock timers belong to the running app. Rebuild them from archived notes at launch.
final class NoteAlarms {
    private var timers=[UUID:Timer]()
    func schedule(_ note:PhaseNote, deliver:@escaping (PhaseNote)->Void) {
        guard let date=note.alarm else {return}
        timers.removeValue(forKey:note.id)?.invalidate()
        if date <= Date() {deliver(note); return}
        let timer=Timer(fire:date,interval:0,repeats:false){[weak self] _ in
            self?.timers.removeValue(forKey:note.id)
            deliver(note)
        }
        timers[note.id]=timer
        RunLoop.main.add(timer,forMode:.common)
    }
    func cancel(_ notes:[PhaseNote]) {
        for note in notes {timers.removeValue(forKey:note.id)?.invalidate()}
    }
}
