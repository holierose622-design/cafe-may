import AppKit
import SwiftUI

struct Recap: Codable {
    let name: String
    let study, rest, completed: UInt64
    let date: Date
}

func duration(_ ms: UInt64) -> String {
    let seconds = ms / 1000
    if seconds >= 3600 {
        return String(format: "%llu:%02llu:%02llu", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }
    return String(format: "%02llu:%02llu", seconds / 60, seconds % 60)
}

extension CafeSnapshot {
    var resting: Bool { is_rest != 0 }
    var awaiting: Bool { due != 0 }
    var clock: String {
        if elapsed >= target { return "+" + duration(elapsed - target) }
        return duration(((target - elapsed + 999) / 1000) * 1000)
    }
    var phaseTitle: String { resting ? "Đang nghỉ" : "Đang học" }
    var prompt: String { resting ? "Học bài thôi" : "Nghỉ ngơi thôi" }
    var action: String { resting ? "Bắt đầu học" : "Bắt đầu nghỉ" }
    var flow: UInt64 { completed + (resting ? 0 : 1) }
}

enum CompanionMode:String,CaseIterable {
    case hidden="Ẩn", session="Theo phiên", assistant="Trợ lý"
}

final class SessionStore: ObservableObject {
    private let settingsFile: PreferencesFile
    @Published private(set) var settingsError: String?
    @Published var showOverlay: Bool {
        didSet {
            save("showOverlay",showOverlay)
            if !overlayEnabled {chat=nil}
            visibilityChanged?(showOverlay && snapshot != nil)
        }
    }
    @Published var assistant:Bool { didSet {save("assistant",assistant);resetChat()} }
    @Published private(set) var sites:[SavedSite]
    var actions:[PetAction] {PetAction.builtIns+sites.map {PetAction.website($0.url)}}
    func title(for action:PetAction)->String {
        guard case .website(let url)=action else {return action.rawValue}
        return sites.first {$0.url==url}?.name ?? action.rawValue
    }
    func addSite(_ input:String,name:String)throws ->PetAction {
        let label=name.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !label.isEmpty else {
            throw NSError(domain:"CafeMay",code:2,userInfo:[NSLocalizedDescriptionKey:"Nhập tên cho nút web."])
        }
        guard let url=PetAction.webAddress(input) else {
            throw NSError(domain:"CafeMay",code:1,userInfo:[NSLocalizedDescriptionKey:"Nhập địa chỉ web HTTP hoặc HTTPS hợp lệ."])
        }
        if let existing=PetAction.builtIns.first(where:{$0.url==url}) {
            throw NSError(domain:"CafeMay",code:3,userInfo:[NSLocalizedDescriptionKey:"Địa chỉ này đã có nút "+existing.rawValue+"."])
        }
        let updated=[SavedSite(name:label,url:url)]+sites.filter {$0.url != url}
        try storeSites(updated)
        return .website(url)
    }
    private func storeSites(_ updated:[SavedSite]) throws {
        try settingsFile.set("sites",updated.map {["name":$0.name,"url":$0.url.absoluteString]})
        sites=updated
    }
    func removeSite(_ site:SavedSite) {
        do {
            try storeSites(sites.filter {$0.url != site.url})
            if petAction == .website(site.url) {petAction=notesEnabled ? .notes : .chatGPT}
        } catch {settingsError="Không xoá được trang web. "+error.localizedDescription}
    }
    @Published var petAction:PetAction { didSet {save("petAction",petAction.rawValue)} }
    var companionMode:CompanionMode {
        get {assistant ? .assistant : showOverlay ? .session : .hidden}
        set {
            if newValue != .assistant {
                let visible=newValue == .session
                if showOverlay != visible {showOverlay=visible}
            }
            let alwaysVisible=newValue == .assistant
            if assistant != alwaysVisible {assistant=alwaysVisible}
        }
    }
    var overlayEnabled:Bool {assistant || showOverlay}
    private var assistantTimer:Timer?
    private(set) var ledger=[PhaseNote]()
    var alarmsChanged:(([PhaseNote],Bool)->Void)?
    func reportAlarmError(_ message:String){settingsError=message}
    private func writeLedger(_ items:[PhaseNote]) throws {
        try settingsFile.set("alarmLedger",try JSONEncoder().encode(items))
        ledger=items
    }
    @Published var manualBreaks: Bool { didSet { save("manualBreaks",manualBreaks) } }
    @Published var shortBreak: Int { didSet { save("shortBreak",shortBreak) } }
    @Published var longBreak: Int { didSet { save("longBreak",longBreak) } }
    @Published var chimesEnabled: Bool { didSet { save("chimesEnabled",chimesEnabled) } }
    private func save(_ key:String, _ value:Any) {
        do { try settingsFile.set(key,value); settingsError = nil }
        catch { settingsError = "Không lưu được cài đặt. " + error.localizedDescription }
    }
    @Published var notesEnabled: Bool { didSet {
        save("notesEnabled",notesEnabled)
        do {
            let notes = ledger
            if notesEnabled { notes.forEach(scheduleAlarm) }
            else { alarms.cancel(notes); reminders=[]; showingNotes=false }
            alarmsChanged?(notesEnabled ? ledger : [],false)
        }
    } }
    @Published var chatEnabled: Bool { didSet { save("chatEnabled",chatEnabled); resetChat() } }
    @Published var chatMinutes: Int { didSet { save("chatMinutes",chatMinutes); resetChat() } }
    @Published var lines: [String] { didSet { save("lines",lines) } }
    @Published var randomChat: Bool { didSet { save("randomChat",randomChat) } }
    @Published var spotlight: Bool { didSet { save("spotlight",spotlight) } }
    @Published private(set) var chat: String?
    @Published private(set) var paused=false
    @Published var showingNotes=false
    @Published var phaseFilter:String?
    @Published var offerReview=false
    @Published private(set) var drafts=[PhaseNote]()
    var presentNotes:(()->Void)?
    private let alarms=NoteAlarms()
    private var seenAlarms:Set<String>
    @Published private(set) var reminders=[PhaseNote]()
    func acknowledge(_ id:UUID) {
        var next=seenAlarms
        next.insert(id.uuidString)
        do {
            try settingsFile.set("seenAlarms",Array(next))
            try writeLedger(ledger.filter {$0.id != id})
            alarmsChanged?(notesEnabled ? ledger : [],false)
            seenAlarms=next
            reminders.removeAll {$0.id==id}
        } catch {settingsError=error.localizedDescription}
    }
    let notebook:Notebook
    private var folderID=UUID(), sessionDate=Date()
    private var pausedAt:UInt64?, excluded:UInt64=0
    private var nextChat:UInt64=0, chatUntil:UInt64=0
    private var lineIndex=0
    var phaseKey:String? { snapshot.map { "Flow " + String($0.flow) + ($0.resting ? " · Nghỉ" : " · Học") } }
    private func timestamp()->UInt64 { (pausedAt ?? now()) - excluded }
    func togglePause() {
        guard snapshot != nil else {return}
        if let at=pausedAt {excluded += now()-at; pausedAt=nil; paused=false}
        else { pausedAt=now(); paused=true; chat=nil }
        tick()
    }
    private func resetChat() {
        chat=nil; nextChat=timestamp()+UInt64(chatMinutes)*60_000
        assistantTimer?.invalidate()
        assistantTimer=nil
        if assistant && chatEnabled && snapshot==nil {
            armAssistantTimer(after:Double(chatMinutes)*60)
        }
    }
    private func armAssistantTimer(after seconds:Double) {
        let timer=Timer(timeInterval:seconds,repeats:false){[weak self] _ in
            guard let self,assistant,chatEnabled,snapshot==nil else {return}
            updateChat(timestamp(),false)
            let deadline=chat == nil ? nextChat : chatUntil
            let current=timestamp()
            armAssistantTimer(after:Double(deadline>current ? deadline-current : 1)/1000)
        }
        RunLoop.main.add(timer,forMode:.common)
        assistantTimer=timer
    }
    private func updateChat(_ stamp:UInt64,_ due:Bool) {
        guard chatEnabled,overlayEnabled,!paused,!due else {if chat != nil {chat=nil};return}
        if chat != nil && stamp>=chatUntil {chat=nil}
        guard stamp>=nextChat else {return}
        nextChat=stamp+UInt64(chatMinutes)*60_000
        let choices=lines.map {$0.trimmingCharacters(in:.whitespacesAndNewlines)}.filter {!$0.isEmpty}
        guard !choices.isEmpty else {return}
        chat=randomChat ? choices.randomElement() : choices[lineIndex % choices.count]
        lineIndex=(lineIndex+1)%choices.count; chatUntil=stamp+10_000
    }
    func dismissChat(){chat=nil}
    func openNotes(phase:String?=nil) {
        guard notesEnabled else {return}
        chat=nil; offerReview=false; phaseFilter=phase; showingNotes=true; presentNotes?()
    }
    @discardableResult func addNote(text:String,task:String,alarm:Date?)->Bool {
        guard notesEnabled,let phaseKey else {return false}
        let note=PhaseNote(phase:phaseFilter ?? phaseKey,text:text,task:task,alarm:alarm)
        do {try registerAlarm(note)} catch {settingsError=error.localizedDescription;return false}
        drafts.append(note)
        if snapshot?.awaiting == true && note.phase == phaseKey {offerReview=true}
        return true
    }
    private func registerAlarm(_ note:PhaseNote) throws {
        guard note.alarm != nil else {return}
        let alarm=PhaseNote(id:note.id,phase:note.phase,text:"",task:note.task,alarm:note.alarm)
        try writeLedger(ledger+[alarm])
        scheduleAlarm(note)
        alarmsChanged?(ledger,true)
    }
    func addFiledNote(text:String,task:String,alarm:Date?,folder:SessionFolder) throws {
        var updated=folder
        let note=PhaseNote(phase:"Ghi chú",text:text,task:task,alarm:alarm)
        updated.notes.append(note)
        try notebook.archive(updated)
        try registerAlarm(note)
    }
    func deleteNote(_ note:PhaseNote,folder:SessionFolder?) throws {
        if var folder {
            folder.notes.removeAll {$0.id==note.id}
            try notebook.archive(folder)
        } else {drafts.removeAll {$0.id==note.id}}
        try removeAlarms([note])
    }
    func deleteFolder(_ folder:SessionFolder) throws {
        try notebook.delete(folder)
        try removeAlarms(folder.notes)
    }
    private func removeAlarms(_ notes:[PhaseNote]) throws {
        let ids=Set(notes.map(\.id))
        try writeLedger(ledger.filter {!ids.contains($0.id)})
        alarms.cancel(notes)
        reminders.removeAll {ids.contains($0.id)}
        alarmsChanged?(notesEnabled ? ledger : [],false)
    }
    private func scheduleAlarm(_ note:PhaseNote) {
        guard !seenAlarms.contains(note.id.uuidString) else {return}
        alarms.schedule(note) { [weak self] item in
            guard let self,notesEnabled,!reminders.contains(where:{$0.id==item.id}) else {return}
            reminders.append(item)
            reminders.sort {($0.alarm ?? .distantPast)<($1.alarm ?? .distantPast)}
        }
    }
    func archiveNotes() throws {
        try notebook.archive(SessionFolder(id:folderID,name:sessionName,created:sessionDate,notes:drafts))
        drafts=[]
    }
    func restoreAlarms() {
        guard notesEnabled else {return}
        do {
            var all=ledger
            var ids=Set(all.map(\.id))
            for note in try notebook.folders().flatMap(\.notes)
                where note.alarm != nil && !seenAlarms.contains(note.id.uuidString) && ids.insert(note.id).inserted {
                all.append(note)
            }
            if all.count != ledger.count {try writeLedger(all)}
            ledger.forEach(scheduleAlarm)
            alarmsChanged?(ledger,false)
        } catch {settingsError=error.localizedDescription}
    }
    func discardNotes(){
        drafts=[]
    }
    func finishInteractively()->Bool {
        guard snapshot != nil else {return true}
        let alreadyPaused=paused
        if !alreadyPaused {togglePause()}
        if !drafts.isEmpty {
            let alert=NSAlert()
            alert.messageText="Lưu ghi chú của phiên này?"
            alert.informativeText=drafts.contains {$0.alarm != nil} ? sessionName+" · Nhắc việc đã đặt vẫn được giữ khi bỏ ghi chú." : sessionName
            for title in ["Lưu và kết thúc","Bỏ ghi chú và kết thúc","Quay lại phiên"] {alert.addButton(withTitle:title)}
            switch alert.runModal() {
            case .alertFirstButtonReturn:
                do {try archiveNotes()} catch {settingsError=error.localizedDescription; if !alreadyPaused {togglePause()}; return false}
            case .alertSecondButtonReturn: discardNotes()
            default: if !alreadyPaused {togglePause()};return false
            }
        }
        stop();return true
    }
    private var shortOverride: UInt32 { manualBreaks ? UInt32(shortBreak) : 0 }
    private var longOverride: UInt32 { manualBreaks ? UInt32(longBreak) : 0 }
    func predictedBreak(flow:UInt64) -> UInt64 {
        cafe_planned_break(UInt64(max(1,minutes))*60_000,flow,shortOverride,longOverride)/60_000
    }
    @Published var name = ""
    @Published var minutes: Int { didSet { save("minutes",minutes) } }
    @Published private(set) var snapshot: CafeSnapshot?
    @Published private(set) var recap: Recap?
    @Published private(set) var sessionName = ""
    var visibilityChanged: ((Bool) -> Void)?
    private var state = CafeSession()
    private var timer: Timer?
    private var sound: NSSound?
    private let now: () -> UInt64

    init(settingsFile: PreferencesFile = .standard, now: @escaping () -> UInt64 = { clock_gettime_nsec_np(CLOCK_UPTIME_RAW) / 1_000_000 }) {
        self.settingsFile = settingsFile
        let settings: CafePreferences
        do { settings = try settingsFile.load() }
        catch {
            settings = CafePreferences([:])
            settingsError = "Không đọc được cài đặt. " + error.localizedDescription
        }
        sites=settings.sites;assistant=settings.assistant;petAction=settings.petAction
        seenAlarms=Set(settings.seenAlarms)
        showOverlay = settings.showOverlay
        manualBreaks = settings.manualBreaks
        shortBreak = settings.shortBreak
        longBreak = settings.longBreak
        chimesEnabled = settings.chimesEnabled
        minutes = settings.minutes
        notebook=Notebook(root:settingsFile.url.deletingLastPathComponent().appendingPathComponent("Sessions"))
        notesEnabled=settings.notesEnabled; chatEnabled=settings.chatEnabled; chatMinutes=settings.chatMinutes
        lines=settings.lines; randomChat=settings.randomChat; spotlight=settings.spotlight
        self.now = now
        if let data=settings.alarmData {do {ledger=try JSONDecoder().decode([PhaseNote].self,from:data)} catch {settingsError=error.localizedDescription}}
        resetChat()
        if let data = UserDefaults.standard.data(forKey: "recap") {
            recap = try? JSONDecoder().decode(Recap.self, from: data)
        }
    }

    func start() {
        guard snapshot == nil else { return }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        sessionName = trimmed.isEmpty ? "Phiên học của mình" : trimmed
        folderID=UUID(); sessionDate=Date(); drafts=[]; paused=false; pausedAt=nil; excluded=0
        offerReview=false; lineIndex=0; resetChat()
        state = cafe_start(UInt32(min(120,max(1,minutes))), now())
        tick()
        assistantTimer?.invalidate();assistantTimer=nil
        let timer = Timer(timeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
        timer.tolerance = 0.1
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        visibilityChanged?(showOverlay)
    }

    func tick() {
        guard state.active != 0 else { return }
        let stamp = timestamp()
        let next = cafe_read(&state, stamp)
        if next.awaiting && snapshot?.awaiting != true { offerReview = notesEnabled && drafts.contains { $0.phase == phaseKey } }
        updateChat(stamp,next.awaiting)
        if !paused && cafe_take_alert(&state, stamp) != 0, chimesEnabled {
            let name = next.resting ? "return" : "rest"
            if let url = Bundle.main.url(forResource: name, withExtension: "wav") {
                sound = NSSound(contentsOf: url, byReference: false)
                sound?.volume = 0.52
                sound?.play()
            }
        }
        snapshot = next
    }

    @Published var reviewAfterTransition:String?
    func confirm() {
        guard !paused else {return}
        let ended=phaseKey
        if cafe_confirm_with_breaks(&state, timestamp(), shortOverride, longOverride) != 0 {
            if offerReview, let ended { reviewAfterTransition=ended }; offerReview=false; tick()
        }
    }

    func stop() {
        guard state.active != 0 else { return }
        let end = cafe_stop(&state, timestamp())
        timer?.invalidate()
        timer = nil
        sound?.stop()
        let result = Recap(name: sessionName, study: end.study, rest: end.rest,
                           completed: end.completed, date: Date())
        recap = result
        if let data = try? JSONEncoder().encode(result) {
            UserDefaults.standard.set(data, forKey: "recap")
        }
        chat=nil; paused=false; pausedAt=nil; excluded=0; offerReview=false; reviewAfterTransition=nil; showingNotes=false
        snapshot = nil
        resetChat()
        visibilityChanged?(false)
    }

    func newSession() {
        recap = nil
        UserDefaults.standard.removeObject(forKey: "recap")
    }
}
