import AppKit
import SwiftUI
import Combine
import UserNotifications

final class PetPanel: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

private final class EditorPanel:NSPanel {
    override var canBecomeKey:Bool {true}
    override var canBecomeMain:Bool {false}
}

private struct PetPortrait:View {
    @ObservedObject var store:SessionStore
    let drag:(NSEvent)->Void
    var body:some View {
        Artwork(mode:store.snapshot?.awaiting == true ? "jump" : store.snapshot?.resting == true ? "rest":"study",
                playing:true,drag:drag)
    }
}

private struct FootMessage:View {
    @ObservedObject var store:SessionStore
    var body:some View {
        if let note=store.reminders.first {ReminderBubble(store:store,note:note)}
    }
}

@MainActor
final class CafeDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private let store = SessionStore()
    private let backgroundAlarms=BackgroundAlarms()
    private lazy var webPanel=WebPanel(store:store)
    private var actions:PetPanel?
    private var siteDialog:EditorPanel?
    private var localMenuMonitor:Any?
    private var globalMenuMonitor:Any?
    private var desk: NSWindow!
    private var pet: PetPanel!
    private var portraitMounted=false
    private var syncQueued=false
    private var observer: AnyCancellable?
    private var shades=[NSPanel]()
    private var top:PetPanel!
    private var foot:PetPanel!
    private var editor:EditorPanel?
    private var topHost:NSHostingView<CompanionBubbles>!

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.regular)
        makeMenu()
        backgroundAlarms.install()
        backgroundAlarms.onError = { [weak self] in self?.store.reportAlarmError($0) }
        store.alarmsChanged = { [weak self] items,ask in self?.backgroundAlarms.update(items,requestPermission:ask) }
        store.restoreAlarms()
        desk = NSWindow(contentRect:NSRect(x:0,y:0,width:835,height:456),
                        styleMask:[.titled,.closable,.miniaturizable,.resizable],
                        backing:.buffered,defer:false)
        desk.title = "Café Mây"
        desk.contentMinSize = NSSize(width:710,height:439)
        desk.isReleasedWhenClosed = false
        desk.contentView = NSHostingView(rootView:Desk(store:store))
        desk.center()
        desk.setFrameAutosaveName("CafeMayDesk")
        desk.makeKeyAndOrderFront(nil)

        pet = floatingPanel("Chibi Café Mây",size:NSSize(width:150,height:152))
        pet.delegate=self
        top=floatingPanel("Thoại chibi",size:NSSize(width:240,height:80))
        topHost=NSHostingView(rootView:CompanionBubbles(store:store))
        topHost.sizingOptions=[.intrinsicContentSize]
        top.contentView=topHost
        foot=floatingPanel("Nhắc việc",size:NSSize(width:210,height:132))
        let message=NSHostingView(rootView:FootMessage(store:store))
        message.sizingOptions=[]
        foot.contentView=message
        if let saved=UserDefaults.standard.string(forKey:"petOrigin") {
            pet.setFrameOrigin(NSPointFromString(saved))
        } else if let r=desk.screen?.visibleFrame {
            pet.setFrameOrigin(NSPoint(x:r.maxX-215,y:r.minY+138))
        }
        constrainPet()
        store.presentNotes = { [weak self] in self?.openEditor() }
        syncPet()
        observer = store.objectWillChange.sink { [weak self] _ in
            guard let self,!syncQueued else {return}
            syncQueued=true
            DispatchQueue.main.async { [weak self] in self?.syncQueued=false;self?.syncPet() }
        }
        store.visibilityChanged = { [weak self] _ in self?.syncPet() }
        NotificationCenter.default.addObserver(self,selector:#selector(screensChanged),
                                               name:NSApplication.didChangeScreenParametersNotification,object:nil)
        NSApp.activate(ignoringOtherApps:true)
    }

    private func mountPortrait() {
        let portrait=NSHostingView(rootView:PetPortrait(store:store) { [weak self] event in
            guard let self else {return}
            if event.type == .rightMouseDown {openActions();return}
            dismissActions()
            if event.type == .leftMouseUp {webPanel.toggle(from:pet);return}
            if event.clickCount == 2 {perform(store.assistant ? store.petAction : .notes);return}
            pet.performDrag(with:event)
            constrainPet()
            placeBubbles()
        })
        portrait.sizingOptions=[]
        pet.contentView=portrait
    }

    private func floatingPanel(_ title:String,size:NSSize)->PetPanel {
        let panel=PetPanel(contentRect:NSRect(origin:.zero,size:size),styleMask:[.borderless,.nonactivatingPanel],backing:.buffered,defer:false)
        panel.title=title
        panel.level = .floating
        panel.isOpaque=false
        panel.backgroundColor = .clear
        panel.hasShadow=false
        panel.hidesOnDeactivate=false
        panel.collectionBehavior=[.canJoinAllSpaces,.fullScreenAuxiliary,.ignoresCycle]
        panel.isReleasedWhenClosed=false
        return panel
    }

    private func perform(_ action:PetAction){
        dismissActions()
        if action == .notes {store.openNotes()} else {webPanel.show(action,from:pet)}
    }
    private func openActions() {
        if actions != nil {dismissActions();return}
        let rows=min(5,(store.actions.count+2)/2)
        let menu=floatingPanel("Tác vụ chibi",size:NSSize(width:216,height:CGFloat(rows*50+6)))
        let host=NSHostingView(rootView:ScrollView {LazyVGrid(columns:[GridItem(.flexible()),GridItem(.flexible())],spacing:4){
            ForEach(PetAction.builtIns,id:\.self){action in
                Button { [weak self] in self?.perform(action) } label:{ Text(action.rawValue).lineLimit(1).truncationMode(.middle) }
                    .buttonStyle(Primary()).disabled(action == .notes && !self.store.notesEnabled)
            }
            Button { [weak self] in self?.openSiteDialog() } label:{Image(systemName:"plus")}
                .buttonStyle(Primary()).accessibilityLabel("Thêm nút web")
            ForEach(store.sites,id:\.url){site in
                Button { [weak self] in self?.perform(.website(site.url)) } label:{Text(site.name).lineLimit(1)}
                    .buttonStyle(Primary()).help(site.url.absoluteString)
            }
        }.padding(5)}.background(RoundedRectangle(cornerRadius:14).fill(Color.cream)))
        host.sizingOptions=[]
        menu.contentView=host
        actions=menu
        placeActions()
        menu.orderFrontRegardless()
        let clicks:NSEvent.EventTypeMask=[.leftMouseDown,.rightMouseDown]
        localMenuMonitor=NSEvent.addLocalMonitorForEvents(matching:clicks){[weak self] event in
            if let self,event.window !== actions,event.window !== pet {dismissActions()}
            return event
        }
        globalMenuMonitor=NSEvent.addGlobalMonitorForEvents(matching:clicks){[weak self] _ in self?.dismissActions()}
    }
    private func openSiteDialog() {
        let origin=actions?.frame.origin ?? pet.frame.origin
        dismissActions()
        if siteDialog==nil {
            let panel=EditorPanel(contentRect:NSRect(x:0,y:0,width:318,height:150),
                                  styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:false)
            panel.title="Thêm nút web"
            panel.level = .floating
            panel.isReleasedWhenClosed=false
            panel.hidesOnDeactivate=false
            panel.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
            panel.delegate=self
            panel.contentView=NSHostingView(rootView:SiteEntry(store:store){ [weak self] _ in
                self?.siteDialog?.close()
                self?.openActions()
            }.padding(16).frame(width:318))
            if let screen=pet.screen {
                panel.setFrame(panel.constrainFrameRect(NSRect(origin:origin,size:panel.frame.size),to:screen),display:false)
            }
            siteDialog=panel
        }
        siteDialog?.orderFrontRegardless()
        siteDialog?.makeKey()
    }

    private func dismissActions(){
        if let localMenuMonitor {NSEvent.removeMonitor(localMenuMonitor)}
        if let globalMenuMonitor {NSEvent.removeMonitor(globalMenuMonitor)}
        localMenuMonitor=nil;globalMenuMonitor=nil
        actions?.orderOut(nil)
        actions=nil
    }
    private func placeActions(){
        guard let actions,let screen=pet.screen else {return}
        let r=screen.visibleFrame,a=pet.frame,size=actions.frame.size
        let x=min(max(a.midX-size.width/2,r.minX),r.maxX-size.width)
        let below=a.minY-size.height
        let y=below>=r.minY ? below : min(a.maxY,r.maxY-size.height)
        actions.setFrameOrigin(NSPoint(x:x,y:y))
    }

    private func openEditor() {
        if editor == nil {
            let panel=EditorPanel(contentRect:NSRect(x:0,y:0,width:440,height:420),
                                  styleMask:[.titled,.closable,.nonactivatingPanel],backing:.buffered,defer:false)
            panel.title="Ghi chú Café Mây"
            panel.level = .floating
            panel.hidesOnDeactivate=false
            panel.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
            panel.delegate=self
            panel.contentView=NSHostingView(rootView:NoteView(store:store){[weak self] in self?.editor?.close()})
            panel.center()
            editor=panel
        }
        editor?.orderFrontRegardless()
        editor?.makeKey()
    }

    func windowWillClose(_ notification:Notification) {
        if let window=notification.object as? NSWindow,window === siteDialog {siteDialog=nil}
        if let window=notification.object as? NSWindow,window === editor {
            editor=nil
            store.showingNotes=false
        }
    }

    private func syncPet() {
        if !store.showingNotes {editor?.close()}
        let visible=store.assistant || store.showOverlay && (store.snapshot != nil || !store.reminders.isEmpty)
        if visible && !portraitMounted {portraitMounted=true;mountPortrait()}
        if !visible && actions != nil {dismissActions()}
        let dim=visible && store.spotlight && store.chat != nil
        let openingShade=dim && shades.isEmpty
        if openingShade {
            for display in NSScreen.screens {
                let shade=floatingPanel("Nền thoại",size:display.frame.size)
                shade.setFrame(display.frame,display:false)
                shade.backgroundColor=NSColor.black.withAlphaComponent(0.55)
                shade.ignoresMouseEvents=true
                shade.orderFrontRegardless()
                shades.append(shade)
            }
        } else if !dim && !shades.isEmpty {
            shades.forEach {$0.orderOut(nil)}
            shades=[]
        }
        placeBubbles()
        for (panel,show) in [(pet!,visible),(top!,visible && (store.snapshot != nil || store.chat != nil)),
                              (foot!,visible && !store.reminders.isEmpty)] {
            if show {
                if !panel.isVisible || openingShade {panel.orderFrontRegardless()}
            } else if panel.isVisible {panel.orderOut(nil)}
        }
    }

    private func placeBubbles() {
        guard let top,let foot,let region=(pet.screen ?? NSScreen.main)?.visibleFrame else {return}
        let anchor=pet.frame
        func place(_ panel:PetPanel,size:NSSize,above:Bool) {
            var x=anchor.midX-size.width/2
            var y=above ? anchor.maxY : anchor.minY-size.height
            if y<region.minY || y+size.height>region.maxY {
                x=anchor.midX<region.midX ? anchor.maxX : anchor.minX-size.width
                y=above ? anchor.midY : anchor.midY-size.height
            }
            x=min(max(x,region.minX),region.maxX-size.width)
            y=min(max(y,region.minY),region.maxY-size.height)
            let frame=NSRect(x:x.rounded(),y:y.rounded(),width:size.width,height:size.height)
            if panel.frame != frame {panel.setFrame(frame,display:true)}
        }
        if store.snapshot != nil || store.chat != nil {
            let fit=topHost.intrinsicContentSize
            place(top,size:NSSize(width:max(116,min(245,ceil(fit.width))),height:max(58,ceil(fit.height))),above:true)
        }
        if !store.reminders.isEmpty {place(foot,size:foot.frame.size,above:false)}
    }

    func windowDidMove(_ notification:Notification) {
        if let window=notification.object as? NSWindow,window === pet {
            placeBubbles()
            placeActions()
            webPanel.followPet()
            if window.isVisible {
                UserDefaults.standard.set(NSStringFromPoint(window.frame.origin),forKey:"petOrigin")
            }
        }
    }
    @objc private func screensChanged() {constrainPet();placeBubbles()}
    private func constrainPet() {
        guard let screen = pet.screen ?? desk.screen ?? NSScreen.main else { return }
        let region = screen.visibleFrame, rect = pet.frame
        let point = NSPoint(x:min(max(rect.minX,region.minX),region.maxX-rect.width),
                            y:min(max(rect.minY,region.minY),region.maxY-rect.height))
        if point != rect.origin { pet.setFrameOrigin(point) }
    }

    @objc func showDesk() { if desk.isMiniaturized { desk.deminiaturize(nil) }; desk.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps:true) }
    func applicationShouldHandleReopen(_ sender:NSApplication,hasVisibleWindows flag:Bool) -> Bool {
        showDesk()
        return true
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender:NSApplication) -> Bool {
        store.snapshot == nil && !store.assistant
    }
    func applicationShouldTerminate(_ sender:NSApplication)->NSApplication.TerminateReply {
        guard store.finishInteractively() else {return .terminateCancel}
        if backgroundAlarms.finishPending({sender.reply(toApplicationShouldTerminate:true)}) {return .terminateLater}
        return .terminateNow
    }
    func applicationWillTerminate(_ notification:Notification) { store.stop() }

    private func makeMenu() {
        let menu = NSMenu()
        let main = NSMenuItem()
        menu.addItem(main)
        let app = NSMenu()
        main.submenu = app
        let show = app.addItem(withTitle:"Mở Café Mây",action:#selector(showDesk),keyEquivalent:"0")
        show.target = self
        app.addItem(.separator())
        app.addItem(withTitle:"Thoát Café Mây",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        let edit = NSMenuItem()
        menu.addItem(edit)
        let editing = NSMenu(title:"Chỉnh sửa")
        edit.submenu = editing
        for (name,selector,key) in [("Hoàn tác","undo:","z"),("Cắt","cut:","x"),("Sao chép","copy:","c"),
                                     ("Dán","paste:","v"),("Chọn tất cả","selectAll:","a")] {
            editing.addItem(withTitle:name,action:Selector(selector),keyEquivalent:key)
        }
        NSApp.mainMenu = menu
    }
}

@main
enum CafeMayApp {
    @MainActor static func main() {
        let app = NSApplication.shared
        let delegate = CafeDelegate()
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
