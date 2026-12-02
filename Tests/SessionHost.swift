import AppKit

@main
enum HostCheck {
    static func main() {
        // Volatile defaults take precedence and the test executable has its own domain.
        UserDefaults.standard.setVolatileDomain(["chimesEnabled":false], forName:UserDefaults.argumentDomain)
        let file = PreferencesFile(url:URL(fileURLWithPath:CommandLine.arguments[1]).appendingPathComponent("settings.plist"))
        let mode = CommandLine.arguments[2]
        if mode != "session" {
            let model = SessionStore(settingsFile:file)
            if mode == "write" {
                model.manualBreaks = true
                model.shortBreak = 9
                model.longBreak = 23
                model.minutes = 41
                model.showOverlay = false
                model.chimesEnabled = false
            } else {
                precondition(model.shortBreak == 9 && model.longBreak == 23 && model.minutes == 41)
                precondition(!model.showOverlay && !model.chimesEnabled)
                precondition(model.manualBreaks == (mode == "read"))
                if mode == "read" { model.manualBreaks = false }
            }
            precondition(model.settingsError == nil)
            print("Fresh process preferences:",mode,"passed")
            return
        }
        var now: UInt64 = 0
        let model = SessionStore(settingsFile:file,now:{ now })
        model.manualBreaks = false
        model.name = "Kiểm thử"
        model.minutes = 1
        model.start()
        precondition(model.snapshot!.clock == "01:00")
        now = 59_999
        model.tick()
        precondition(!model.snapshot!.awaiting && model.snapshot!.clock == "00:01")
        now += 1
        model.tick()
        precondition(model.snapshot!.awaiting && !model.snapshot!.resting)
        now += 70_000
        model.tick()
        precondition(model.snapshot!.clock == "+01:10")
        model.confirm()
        precondition(model.snapshot!.resting && !model.snapshot!.awaiting)
        now += 90_000
        model.tick()
        precondition(model.snapshot!.awaiting && model.snapshot!.clock == "+00:30")
        model.confirm()
        model.confirm()
        precondition(!model.snapshot!.resting && model.snapshot!.flow == 2)
        now += 15_000
        model.stop()
        precondition(model.recap!.study == 145_000 && model.recap!.rest == 90_000)
        precondition(model.snapshot == nil && model.recap!.completed == 1)
        precondition(SessionStore(settingsFile:file).recap?.name == "Kiểm thử")
        model.newSession()
        model.manualBreaks = true
        model.shortBreak = 2
        model.longBreak = 7
        model.showOverlay = false
        var visible: Bool?
        model.visibilityChanged = { visible = $0 }
        model.start()
        precondition(visible == false)
        model.showOverlay = true
        precondition(visible == true)
        model.showOverlay = false
        for flow in 1...4 {
            now += 60_000
            model.confirm()
            let expected: UInt64 = flow == 4 ? 420_000 : 120_000
            precondition(model.snapshot!.target == expected)
            if flow == 4 {
                model.manualBreaks = false
                precondition(model.snapshot!.target == expected)
            }
            now += expected
            model.confirm()
        }
        now += 7 * 60_000
        model.confirm()
        precondition(model.snapshot!.target == cafe_break_ms(7 * 60_000,5))
        precondition(model.predictedBreak(flow:4) == 15)
        let reopened = SessionStore(settingsFile:file)
        precondition(!reopened.showOverlay && !reopened.manualBreaks && reopened.longBreak == 7)
        model.stop()
        model.newSession()
        model.minutes=1
        model.notesEnabled=true;model.chatEnabled=true;model.showOverlay=true
        model.chatMinutes=1;model.lines=["Một","Hai"];model.randomChat=false
        model.minutes=4;model.name="../Café / Mây"
        model.start()
        now += 60_000;model.tick()
        precondition(model.chat=="Một")
        model.addNote(text:"Trang 12",task:"",alarm:nil)
        model.togglePause()
        let frozen=model.snapshot!.study
        now += 600_000;model.tick()
        precondition(model.snapshot!.study==frozen && model.paused && model.chat==nil)
        model.togglePause()
        now += 60_000;model.tick()
        precondition(model.chat=="Hai")
        now += 125_000;model.tick()
        precondition(model.offerReview && model.snapshot!.clock=="+00:05")
        model.togglePause();now += 40_000;model.confirm()
        precondition(!model.snapshot!.resting)
        model.togglePause();model.confirm()
        precondition(model.reviewAfterTransition=="Flow 1 · Học")
        model.addNote(text:"Uống nước",task:"",alarm:nil)
        now += 20_000;model.togglePause()
        now += 120_000;model.tick()
        precondition(model.snapshot!.rest==20_000)
        try! model.archiveNotes()
        let folder=try! model.notebook.folders().first!
        precondition(folder.name==model.sessionName && folder.notes.map(\.phase)==["Flow 1 · Học","Flow 1 · Nghỉ"])
        model.stop()
        precondition(model.recap!.study==245_000 && model.recap!.rest==20_000)
        let loaded=SessionStore(settingsFile:file)
        precondition(loaded.chatEnabled && loaded.chatMinutes==1 && loaded.lines==["Một","Hai"])
        model.newSession()
        model.start()
        var editorRequests=0
        model.presentNotes={editorRequests += 1}
        model.openNotes()
        precondition(editorRequests==1 && model.showingNotes)
        model.addNote(text:"",task:"Đầu",alarm:Date().addingTimeInterval(-2))
        model.addNote(text:"",task:"Sau",alarm:Date().addingTimeInterval(0.05))
        RunLoop.main.run(until:Date().addingTimeInterval(0.25))
        precondition(model.reminders.map(\.task)==["Đầu","Sau"])
        try! model.archiveNotes()
        model.stop()
        model.acknowledge(model.reminders[0].id)
        let restored=SessionStore(settingsFile:file)
        restored.restoreAlarms()
        restored.restoreAlarms()
        precondition(restored.reminders.map(\.task)==["Sau"])
        restored.acknowledge(restored.reminders[0].id)
        restored.restoreAlarms()
        precondition(restored.reminders.isEmpty)
        let personal=SessionFolder(name:"Việc riêng",created:Date(),notes:[])
        try! restored.addFiledNote(text:"Mua trà",task:"Mua trà",alarm:Date().addingTimeInterval(7200),folder:personal)
        var saved=try! restored.notebook.folders().first {$0.id==personal.id}!
        precondition(saved.notes.count==1 && restored.ledger.count==1)
        try! restored.deleteNote(saved.notes[0],folder:saved)
        saved=try! restored.notebook.folders().first {$0.id==personal.id}!
        precondition(saved.notes.isEmpty && restored.ledger.isEmpty)
        restored.assistant=true
        restored.petAction = .messenger
        restored.start()
        restored.addNote(text:"Bỏ bản nháp",task:"Tưới cây",alarm:Date().addingTimeInterval(3600))
        restored.discardNotes()
        restored.stop()
        let fresh=SessionStore(settingsFile:file)
        fresh.restoreAlarms()
        precondition(fresh.assistant && fresh.petAction == .messenger && fresh.ledger.map(\.task)==["Tưới cây"] && fresh.ledger[0].text.isEmpty)
        try! fresh.addFiledNote(text:"Khác",task:"Việc",alarm:Date().addingTimeInterval(7200),folder:saved)
        saved=try! fresh.notebook.folders().first {$0.id==personal.id}!
        try! fresh.deleteFolder(saved)
        let remaining=try! fresh.notebook.folders()
        precondition(!remaining.contains {$0.id==personal.id} && fresh.ledger.map(\.task)==["Tưới cây"])
        let legacy=CafePreferences(["sites":["https://old.example/path"],"petAction":"https://old.example/path"])
        precondition(legacy.sites.first?.name=="old.example" && legacy.petAction.url==legacy.sites.first?.url)
        let site=try! fresh.addSite(" Example.com/learn?q=1 ",name:"Học bài")
        let again=try! fresh.addSite("https://example.com/learn?q=1",name:"Từ điển")
        fresh.petAction=site
        let checked=SessionStore(settingsFile:file)
        precondition(checked.sites.count==1 && checked.petAction==again && checked.actions.contains(site))
        precondition((try? fresh.addSite("file:///tmp/private",name:"Test"))==nil)
        precondition(checked.title(for:again)=="Từ điển" && (try? fresh.addSite("example.org",name:"   "))==nil)
        let other=try! checked.addSite("other.example",name:"Từ điển")
        checked.removeSite(checked.sites.first {$0.url==other.url}!)
        precondition(checked.petAction==site && checked.actions.contains(site) && !checked.actions.contains(other))
        checked.notesEnabled=true
        checked.removeSite(checked.sites[0])
        let afterRemoval=SessionStore(settingsFile:file)
        precondition(checked.petAction == .notes && afterRemoval.petAction == .notes)
        precondition(afterRemoval.sites.isEmpty && afterRemoval.actions==PetAction.builtIns)
        afterRemoval.notesEnabled=false
        afterRemoval.petAction=try! afterRemoval.addSite("legacy.example",name:"Trang")
        afterRemoval.removeSite(afterRemoval.sites[0])
        precondition(SessionStore(settingsFile:file).petAction == .chatGPT)
        checked.showOverlay=false
        checked.assistant=true
        precondition(checked.companionMode == .assistant)
        for mode in [CompanionMode.session,.hidden,.assistant] {
            checked.companionMode=mode
            let reopened=SessionStore(settingsFile:file)
            precondition(reopened.companionMode==mode && reopened.overlayEnabled==(mode != .hidden))
        }
        print("Companion display modes and existing preference keys passed.")
        print("Saved website removal, same-name selection and persistent fallback passed.")
        print("Saved website, duplicate detection and persisted double-click selection passed.")
        print("Standalone folder CRUD, draft-independent alarms and assistant preferences passed.")
        print("Local timer, persistent acknowledgement, ordered overdue replay and editor callback passed.")
        print("Pause, overdue transitions, chat cadence, archived phase notes passed.")
        print("Manual short/long breaks, restore, live overlay and persistence passed.")
        print("Swift/Rust session lifecycle, overtime and persisted recap passed.")
    }
}
