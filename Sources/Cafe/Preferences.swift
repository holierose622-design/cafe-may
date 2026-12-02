import Foundation
import Darwin

enum PetAction:Hashable {
    case notes, chatGPT, gemini, messenger, website(URL)
    static let builtIns:[Self]=[.notes,.chatGPT,.gemini,.messenger]
    var rawValue:String {
        switch self {
        case .notes:return "Ghi chú"
        case .chatGPT:return "ChatGPT"
        case .gemini:return "Gemini"
        case .messenger:return "Messenger"
        case .website(let url):return url.absoluteString
        }
    }
    var url:URL? {
        switch self {
        case .notes:return nil
        case .chatGPT:return URL(string:"https://chatgpt.com")
        case .gemini:return URL(string:"https://gemini.google.com")
        case .messenger:return URL(string:"https://www.facebook.com/messages")
        case .website(let url):return url
        }
    }
    static func webAddress(_ text:String)->URL? {
        let value=text.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !value.isEmpty,value.rangeOfCharacter(from:.whitespacesAndNewlines)==nil else {return nil}
        let candidate=value.contains("://") ? value : "https://"+value
        guard var parts=URLComponents(string:candidate),let scheme=parts.scheme?.lowercased(),
              ["http","https"].contains(scheme),let host=parts.host,!host.isEmpty,
              parts.user==nil,parts.password==nil else {return nil}
        parts.scheme=scheme
        parts.host=host.lowercased()
        if parts.path=="/" {parts.path=""}
        return parts.url
    }
}
struct SavedSite {
    let name:String
    let url:URL
}
struct CafePreferences {
    var sites=[SavedSite]()
    var assistant=false
    var petAction=PetAction.notes
    var alarmData:Data?
    var showOverlay = true
    var manualBreaks = false
    var shortBreak = 5
    var longBreak = 15
    var minutes = 25
    var chimesEnabled = true

    var seenAlarms = [String]()
    var notesEnabled = true
    var chatEnabled = false
    var chatMinutes = 10
    var lines = ["Nhớ thả lỏng vai một chút nhé!"]
    var randomChat = false
    var spotlight = false

    init(_ values: [String:Any]) {
        assistant=values["assistant"] as? Bool ?? false
        if let rows=values["sites"] as? [[String:String]] {
            sites=rows.compactMap { row in
                guard let name=row["name"],let url=PetAction.webAddress(row["url"] ?? "") else {return nil}
                return SavedSite(name:name,url:url)
            }
        } else {
            sites=(values["sites"] as? [String] ?? []).compactMap(PetAction.webAddress).map {
                SavedSite(name:$0.host ?? $0.absoluteString,url:$0)
            }
        }
        petAction=(PetAction.builtIns+sites.map {PetAction.website($0.url)}).first {$0.rawValue==values["petAction"] as? String} ?? .notes
        alarmData=values["alarmLedger"] as? Data
        showOverlay = values["showOverlay"] as? Bool ?? true
        manualBreaks = values["manualBreaks"] as? Bool ?? false
        chimesEnabled = values["chimesEnabled"] as? Bool ?? true
        func minutesValue(_ key:String, _ fallback:Int) -> Int {
            min(120,max(1,values[key] as? Int ?? fallback))
        }
        seenAlarms = values["seenAlarms"] as? [String] ?? []
        notesEnabled = values["notesEnabled"] as? Bool ?? true
        chatEnabled = values["chatEnabled"] as? Bool ?? false
        randomChat = values["randomChat"] as? Bool ?? false
        spotlight = values["spotlight"] as? Bool ?? false
        if let saved = values["lines"] as? [String], !saved.isEmpty {lines=saved}
        chatMinutes = minutesValue("chatMinutes",10)
        shortBreak = minutesValue("shortBreak",5)
        longBreak = minutesValue("longBreak",15)
        minutes = minutesValue("minutes",25)
    }
}

struct PreferencesFile {
    let url: URL
    static let standard = PreferencesFile(url: FileManager.default.urls(for:.applicationSupportDirectory,
        in:.userDomainMask)[0].appendingPathComponent("CafeMay/settings.plist"))

    private func read(_ path:URL) throws -> [String:Any] {
        do {
            let data = try Data(contentsOf:path)
            guard let values = try PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any] else {
                throw CocoaError(.propertyListReadCorrupt)
            }
            return values
        } catch let error as CocoaError where error.code == .fileReadNoSuchFile {
            // Adopt values written by earlier versions on the first change.
            let defaults = UserDefaults.standard
            var values = [String:Any]()
            for key in ["showOverlay","manualBreaks","shortBreak","longBreak","minutes","chimesEnabled"] {
                values[key] = defaults.object(forKey:key)
            }
            return values
        }
    }

    func load() throws -> CafePreferences { try CafePreferences(read(url)) }

    func set(_ key:String, _ value:Any) throws {
        try FileManager.default.createDirectory(at:url.deletingLastPathComponent(),withIntermediateDirectories:true)
        // Use a separate lock inode because atomic writes replace the plist inode.
        let lock = open(url.appendingPathExtension("lock").path, O_RDWR | O_CREAT | O_CLOEXEC, 0o600)
        guard lock >= 0 else { throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO) }
        defer { close(lock) }
        while flock(lock,LOCK_EX) != 0 {
            if errno != EINTR { throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO) }
        }
        var values = try read(url)
        values[key] = value
        let data = try PropertyListSerialization.data(fromPropertyList:values,format:.binary,options:0)
        try data.write(to:url,options:.atomic)
    }
}
