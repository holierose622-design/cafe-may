import AppKit
import WebKit
import SwiftUI
import Combine

private final class ChatWindow:NSPanel {
    override var canBecomeKey:Bool {true}
    override var canBecomeMain:Bool {false}
}
private final class ChatHeader:NSStackView {
    override func mouseDown(with event:NSEvent){window?.performDrag(with:event)}
}
private final class ResizeGrip:NSView {
    private var initialFrame:NSRect?
    private var start=NSPoint.zero
    var finished:((NSSize)->Void)?
    override func acceptsFirstMouse(for event:NSEvent?)->Bool {true}
    override func draw(_ dirtyRect:NSRect){
        NSColor.secondaryLabelColor.setStroke()
        let path=NSBezierPath()
        for length in [5,10,15] {
            path.move(to:NSPoint(x:bounds.maxX-5-CGFloat(length),y:5))
            path.line(to:NSPoint(x:bounds.maxX-5,y:5+CGFloat(length)))
        }
        path.lineWidth=1.6
        path.stroke()
    }
    override func mouseDown(with event:NSEvent){
        guard let window else {return}
        initialFrame=window.frame
        start=window.convertPoint(toScreen:event.locationInWindow)
    }
    override func mouseDragged(with event:NSEvent){
        guard let window,let frame=initialFrame,let region=window.screen?.visibleFrame else {return}
        let point=window.convertPoint(toScreen:event.locationInWindow)
        let width=min(region.width,max(window.contentMinSize.width,frame.width+point.x-start.x))
        let height=min(region.height,max(window.contentMinSize.height,frame.height+start.y-point.y))
        let x=min(max(frame.minX,region.minX),region.maxX-width)
        let y=min(max(frame.maxY-height,region.minY),region.maxY-height)
        window.setFrame(NSRect(x:x,y:y,width:width,height:height),display:true)
    }
    override func mouseUp(with event:NSEvent){
        if initialFrame != nil,let window {finished?(window.frame.size)}
        initialFrame=nil
    }
}
private final class BubbleShell:NSView {
    let card=NSView()
    let grip=ResizeGrip()
    static let cream=NSColor(srgbRed:0.995,green:0.974,blue:0.928,alpha:1)
    var anchor=NSPoint.zero {didSet{needsDisplay=true}}
    override init(frame:NSRect) {
        super.init(frame:frame)
        card.wantsLayer=true
        card.layer?.cornerRadius=20
        card.layer?.masksToBounds=true
        card.layer?.backgroundColor=Self.cream.cgColor
        addSubview(card)
        grip.toolTip="Kéo để đổi kích thước"
        addSubview(grip)
    }
    required init?(coder:NSCoder){fatalError()}
    override func layout(){
        super.layout()
        card.frame=bounds.insetBy(dx:12,dy:4)
        grip.frame=NSRect(x:card.frame.maxX-36,y:card.frame.minY+3,width:28,height:23)
    }
    override func draw(_ dirtyRect:NSRect){
        guard let window else {return}
        let target=window.convertPoint(fromScreen:anchor)
        let left=target.x<bounds.midX
        let edge=left ? card.frame.minX+1 : card.frame.maxX-1
        let y=min(max(32,target.y),bounds.height-32)
        let path=NSBezierPath()
        path.move(to:NSPoint(x:edge,y:y-11))
        path.line(to:NSPoint(x:left ? 0:bounds.width,y:y))
        path.line(to:NSPoint(x:edge,y:y+11))
        path.close();Self.cream.setFill();path.fill()
    }
}

/// Retain only visited sites, and detach inactive pages from the window.
final class WebPanel:NSObject,NSWindowDelegate,WKNavigationDelegate,WKUIDelegate {
    private var preferredSize:NSSize = {
        let size=NSSizeFromString(UserDefaults.standard.string(forKey:"webBubbleSize") ?? "")
        return size.width>=380 && size.height>=300 ? size : NSSize(width:520,height:560)
    }()
    private func remember(_ size:NSSize){
        preferredSize=size
        UserDefaults.standard.set(NSStringFromSize(size),forKey:"webBubbleSize")
    }
    private let store:SessionStore
    private var siteObserver:AnyCancellable?
    private var siteEntry:NSPopover?
    init(store:SessionStore) {
        self.store=store
        super.init()
        siteObserver=store.$sites.sink { [weak self] sites in self?.refreshPicker(sites) }
    }
    private func refreshPicker(_ sites:[SavedSite]){
        let entries=PetAction.builtIns.filter {$0.url != nil}.map {($0.rawValue,$0)}
            + sites.map {($0.name,PetAction.website($0.url))}
        let available=Set(entries.map {$0.1})
        for action in Set(pages.keys).subtracting(available) {
            releasePage(action)
        }
        messages=messages.filter {available.contains($0.key)}
        if let provider,!available.contains(provider) {
            hide()
            self.provider=entries.map(\.1).first {pages[$0] != nil}
            // The next open must mount the retained page in the viewport.
        }
        guard let picker else {return}
        picker.removeAllItems()
        for (name,action) in entries {
            let item=NSMenuItem(title:name,action:nil,keyEquivalent:"")
            item.representedObject=action.rawValue
            picker.menu?.addItem(item)
        }
        if let provider {selectProvider(provider);panel?.title=picker.titleOfSelectedItem ?? provider.rawValue}
    }
    private func selectProvider(_ action:PetAction){
        let item=picker?.itemArray.first {($0.representedObject as? String)==action.rawValue}
        picker?.select(item)
    }
    private var panel:NSPanel?
    private let viewport=NSView()
    private var pages=[PetAction:WKWebView]()
    private var messages=[PetAction:String]()
    private var browser:WKWebView? {provider.flatMap {pages[$0]}}
    private var provider:PetAction?
    private let status=NSTextField(labelWithString:"")

    private weak var picker:NSPopUpButton?
    private weak var shell:BubbleShell?
    private weak var pet:NSWindow?
    func toggle(from pet:NSWindow) {
        if panel?.isVisible==true {hide()}
        else if let provider {show(provider,from:pet)}
    }
    func followPet(){
        guard panel?.isVisible==true else {return}
        position()
    }
    private func position(){
        guard let pet,let panel,let screen=pet.screen ?? NSScreen.main else {return}
        let r=screen.visibleFrame,a=pet.frame
        let right=r.maxX-a.maxX,left=a.minX-r.minX
        let width=min(preferredSize.width,r.width)
        let height=min(preferredSize.height,r.height)
        let x=right>=left ? a.maxX : a.minX-width
        let y=min(max(a.midY-height/2,r.minY),r.maxY-height)
        panel.setFrame(NSRect(x:min(max(x,r.minX),r.maxX-width),y:y,width:width,height:height),display:true)
        shell?.anchor=NSPoint(x:a.midX,y:a.midY)
    }
    func show(_ action:PetAction,from pet:NSWindow) {
        self.pet=pet
        guard action.url != nil,store.actions.contains(action) else {return}
        if panel==nil {
            let window=ChatWindow(contentRect:NSRect(x:0,y:0,width:520,height:560),
                               styleMask:[.borderless,.resizable,.nonactivatingPanel],backing:.buffered,defer:false)
            window.isReleasedWhenClosed=false
            window.hidesOnDeactivate=false
            window.level = .floating
            window.collectionBehavior=[.moveToActiveSpace,.fullScreenAuxiliary]
            window.isOpaque=false
            window.backgroundColor = .clear
            window.hasShadow=true
            window.contentMinSize=NSSize(width:380,height:300)
            window.delegate=self
            let name=NSPopUpButton()
            name.widthAnchor.constraint(lessThanOrEqualToConstant:145).isActive=true
            name.target=self
            name.action=#selector(switchSite)
            name.font=NSFont(name:"Itim-Regular",size:17) ?? .systemFont(ofSize:17)
            name.setAccessibilityLabel("Chọn trang")
            let controls=ChatHeader()
            controls.addArrangedSubview(name)
            let plus=NSButton(image:NSImage(systemSymbolName:"plus",accessibilityDescription:"Thêm nút web")!,target:self,action:#selector(addWebsite(_:)))
            plus.toolTip="Thêm nút web"
            plus.isBordered=false
            controls.addArrangedSubview(plus)
            controls.addArrangedSubview(NSView())
            let sizes=NSPopUpButton(frame:.zero,pullsDown:true)
            sizes.addItems(withTitles:["Cỡ","Nhỏ","Vừa","Lớn"])
            sizes.toolTip="Kích thước bong bóng"
            sizes.target=self
            sizes.action=#selector(selectSize(_:))
            controls.addArrangedSubview(sizes)
            for (symbol,label,selector) in [("arrow.clockwise","Tải lại",#selector(retry)),
                ("safari","Mở trong trình duyệt",#selector(external)),("chevron.down","Thu gọn",#selector(hide)),
                ("xmark","Đóng bong bóng và các trang",#selector(closePage))] {
                let button=NSButton(image:NSImage(systemSymbolName:symbol,accessibilityDescription:label)!,target:self,action:selector)
                button.isBordered=false;button.toolTip=label;button.setAccessibilityLabel(label)
                button.widthAnchor.constraint(equalToConstant:32).isActive=true
                button.heightAnchor.constraint(equalToConstant:32).isActive=true
                controls.addArrangedSubview(button)
            }
            controls.edgeInsets=NSEdgeInsets(top:3,left:14,bottom:3,right:8)
            status.isHidden=true
            let stack=NSStackView(views:[controls,status,viewport])
            stack.orientation = .vertical
            stack.spacing=0
            let shell=BubbleShell(frame:NSRect(origin:.zero,size:window.frame.size))
            shell.grip.finished={ [weak self] size in self?.remember(size) }
            shell.appearance=NSAppearance(named:.aqua)
            stack.translatesAutoresizingMaskIntoConstraints=false
            shell.card.addSubview(stack)
            NSLayoutConstraint.activate([stack.leadingAnchor.constraint(equalTo:shell.card.leadingAnchor),
                stack.trailingAnchor.constraint(equalTo:shell.card.trailingAnchor),
                stack.topAnchor.constraint(equalTo:shell.card.topAnchor),stack.bottomAnchor.constraint(equalTo:shell.card.bottomAnchor,constant:-26),
                viewport.widthAnchor.constraint(equalTo:stack.widthAnchor),controls.widthAnchor.constraint(equalTo:stack.widthAnchor)])
            window.contentView=shell
            self.shell=shell
            picker=name
            refreshPicker(store.sites)
            panel=window
        }
        if panel?.isVisible != true {position()}
        panel?.orderFrontRegardless()
        panel?.makeKey()
        if provider==action,let page=pages[action],page.superview===viewport {return}
        browser?.removeFromSuperview()
        provider=action
        selectProvider(action)
        panel?.title=store.title(for:action)
        if let page=pages[action] {
            mount(page)
            updateStatus()
        } else {
            messages[action]="Đang mở "+store.title(for:action)+"…"
            updateStatus()
            panel?.displayIfNeeded()
            DispatchQueue.main.async { [weak self] in
                guard let self,provider==action,pages[action]==nil,panel?.isVisible==true,let url=action.url else {return}
                let page=WKWebView(frame:viewport.bounds)
                page.navigationDelegate=self
                page.uiDelegate=self
                pages[action]=page
                mount(page)
                page.load(URLRequest(url:url))
            }
        }
    }
    @objc private func selectSize(_ sender:NSPopUpButton){
        let sizes=[NSSize(width:390,height:360),NSSize(width:520,height:560),NSSize(width:820,height:720)]
        let index=sender.indexOfSelectedItem-1
        guard sizes.indices.contains(index) else {return}
        remember(sizes[index])
        position()
    }
    func windowDidEndLiveResize(_ notification:Notification){
        if let panel {remember(panel.frame.size)}
    }
    private func mount(_ page:WKWebView){
        page.frame=viewport.bounds
        page.autoresizingMask=[.width,.height]
        viewport.addSubview(page)
        panel?.makeFirstResponder(page)
    }
    private func updateStatus(){
        let message=provider.flatMap {messages[$0]}
        status.stringValue=message ?? ""
        status.isHidden=message==nil
    }
    @objc private func switchSite(){
        guard let pet,let key=picker?.selectedItem?.representedObject as? String,
              let site=store.actions.first(where:{$0.rawValue==key}) else {return}
        show(site,from:pet)
    }
    @objc private func addWebsite(_ sender:NSButton){
        guard let pet else {return}
        siteEntry?.close()
        let popover=NSPopover()
        popover.behavior = .transient
        popover.contentViewController=NSHostingController(rootView:SiteEntry(store:store){ [weak self] site in
            self?.siteEntry?.close()
            self?.show(site,from:pet)
        }.padding().frame(width:320))
        siteEntry=popover
        popover.show(relativeTo:sender.bounds,of:sender,preferredEdge:.minY)
    }
    func windowDidMove(_ notification:Notification){shell?.needsDisplay=true}
    func windowDidResize(_ notification:Notification){shell?.needsDisplay=true}
    @objc private func closePage(){panel?.close()}
    @objc private func hide(){panel?.orderOut(nil)}
    @objc private func retry(){
        if browser?.url != nil {browser?.reload()}
        else if let url=provider?.url {browser?.load(URLRequest(url:url))}
    }
    @objc private func external(){if let url=provider?.url {NSWorkspace.shared.open(url)}}
    private func releasePage(_ action:PetAction){
        guard let page=pages.removeValue(forKey:action) else {return}
        page.navigationDelegate=nil
        page.uiDelegate=nil
        page.stopLoading()
        page.removeFromSuperview()
    }
    func windowWillClose(_ notification:Notification){
        siteEntry?.close();siteEntry=nil
        for action in Array(pages.keys) {releasePage(action)}
        messages.removeAll()
        panel?.contentView=nil
        viewport.removeFromSuperview()
        panel=nil
        provider=nil
    }
    func webView(_ webView:WKWebView,createWebViewWith configuration:WKWebViewConfiguration,
                 for navigationAction:WKNavigationAction,windowFeatures:WKWindowFeatures)->WKWebView? {
        if navigationAction.targetFrame==nil,let url=navigationAction.request.url,["https","http"].contains(url.scheme) {
            webView.load(navigationAction.request)
        }
        return nil
    }
    private func setMessage(_ message:String?,for page:WKWebView){
        guard let site=pages.first(where:{$0.value===page})?.key else {return}
        messages[site]=message
        if site==provider {updateStatus()}
    }
    func webView(_ webView:WKWebView,didFinish navigation:WKNavigation!){setMessage(nil,for:webView)}
    func webView(_ webView:WKWebView,didFailProvisionalNavigation navigation:WKNavigation!,withError error:Error){
        if (error as NSError).code != NSURLErrorCancelled {setMessage("Không tải được trang. Hãy thử tải lại.",for:webView)}
    }
    func webViewWebContentProcessDidTerminate(_ webView:WKWebView){
        setMessage("Trang đã dừng. Bấm Tải lại để tiếp tục.",for:webView)
    }
}
