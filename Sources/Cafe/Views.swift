import SwiftUI

extension Color {
    static let ink = Color(red:0.15,green:0.21,blue:0.26)
    static let sea = Color(red:0.10,green:0.30,blue:0.42)
    static let cream = Color(red:0.995,green:0.974,blue:0.928)
    static let biscuit = Color(red:0.88,green:0.82,blue:0.70)
    static let muted = Color(red:0.37,green:0.36,blue:0.33)
    static let honey = Color(red:0.97,green:0.78,blue:0.44)
}

struct Primary: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(CafeType.font(15))
            .frame(maxWidth:.infinity,minHeight:46).foregroundStyle(.white)
            .background(RoundedRectangle(cornerRadius:14).fill(Color.sea))
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

private func title(_ text: String) -> some View {
    Text(text).font(CafeType.font(32)).foregroundStyle(Color.ink)
}

private struct BreakPlan: View {
    let short, long: UInt64
    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            Text("Nhịp học dự kiến")
            HStack(spacing:5) {
                ForEach(0..<4) { n in
                    Capsule().fill(Color.sea.opacity(0.75)).frame(height:7)
                    Capsule().fill(Color.honey).frame(width:n == 3 ? 24:10,height:7)
                }
            }.accessibilityHidden(true)
            Text("Nghỉ \(short) phút sau mỗi flow, \(long) phút sau flow thứ tư.")
                .font(CafeType.font(12)).foregroundStyle(Color.muted).fixedSize(horizontal:false,vertical:true)
        }.padding(14).background(RoundedRectangle(cornerRadius:14).fill(Color.biscuit.opacity(0.24)))
    }
}

struct Desk: View {
    @ObservedObject var store: SessionStore
    @State private var showingSettings = false
    @State private var durationText = ""
    private var validMinutes: Int? {
        guard let n = Int(durationText), (1...120).contains(n) else { return nil }
        return n
    }
    private func editTime(_ n: Int) {
        let value = min(120,max(1,n))
        durationText = String(value)
        store.minutes = value
    }
    var body: some View {
        HStack(spacing:0) {
            ZStack {
                Artwork(playing:true).accessibilityLabel("Chibi uống trà trong quán Café Mây")
                LinearGradient(colors:[.black.opacity(0.55),.clear,.clear,.black.opacity(0.5)],startPoint:.top,endPoint:.bottom).allowsHitTesting(false)
                VStack(alignment:.leading,spacing:0) {
                    HStack(spacing:12) {
                        if let cup = RigArt.image("brand-cup.png") {
                            Image(nsImage:cup).resizable().scaledToFit().frame(width:36,height:30)
                        }
                        Text("Café Mây").font(CafeType.font(27))
                    }.padding(.horizontal,28).padding(.top,28)
                    Spacer(minLength:10)
                    HStack {
                        Label("Pomodoro",systemImage:"timer").font(CafeType.font(13))
                        Spacer()
                        if store.snapshot != nil { cancelSession }
                        Button { showingSettings = true } label: {
                            Image(systemName:"gearshape.fill").frame(width:36,height:32)
                                .background(Capsule().fill(.white.opacity(0.13)))
                        }.buttonStyle(.plain).accessibilityLabel("Cài đặt").help("Cài đặt")
                        .keyboardShortcut(",",modifiers:.command)
                        Button {
                            store.chimesEnabled.toggle()
                        } label: { Image(systemName:store.chimesEnabled ? "speaker.wave.2.fill":"speaker.slash.fill")
                            .frame(width:36,height:32).background(Capsule().fill(.white.opacity(0.13))) }
                        .buttonStyle(.plain).accessibilityLabel(store.chimesEnabled ? "Tắt chuông":"Bật chuông")
                        .help(store.chimesEnabled ? "Tắt chuông":"Bật chuông")
                    }.padding(.horizontal,26).padding(.bottom,21)
                }.foregroundStyle(Color.cream)
            }
            VStack(alignment:.leading,spacing:0) {
                if let error = store.settingsError { Text(error).foregroundStyle(.red) }
                if let s = store.snapshot { ViewThatFits(in:.vertical) {running(s); ScrollView {running(s)} } }
                else if let r = store.recap { summary(r) }
                else { setup }
            }.padding(.horizontal,25).padding(.top,store.notesEnabled ? 42:24).padding(.bottom,18).frame(width:335)
                .frame(maxHeight:.infinity).background(Color.cream)
        }
        .overlay(alignment:.topTrailing) {
                if store.notesEnabled {
                    Button {store.openNotes()} label:{
                        Image(systemName:"note.text").padding(5)
                    }.buttonStyle(.plain).accessibilityLabel("Ghi chú").help("Ghi chú").padding(8)
                }
        }
        .font(CafeType.font(14)).foregroundStyle(Color.ink).preferredColorScheme(.light)
        .onChange(of:store.reviewAfterTransition) { phase in
            guard let phase,store.notesEnabled else {return}
            if !store.overlayEnabled {
                let alert=NSAlert();alert.messageText="Xem ghi chú của pha vừa xong?"
                alert.addButton(withTitle:"Xem ghi chú");alert.addButton(withTitle:"Để sau")
                if alert.runModal() == .alertFirstButtonReturn {store.openNotes(phase:phase)}
                store.reviewAfterTransition=nil
            }
        }
        .sheet(isPresented:$showingSettings) { CafeSettings(store:store) }
        .onAppear { durationText = String(store.minutes) }
    }
    private var setup: some View {
        VStack(alignment:.leading,spacing:18) {
            title("Phiên học mới")
            VStack(alignment:.leading,spacing:7) {
                Text("Tên phiên")
                TextField("Bạn muốn học gì?",text:$store.name)
                    .textFieldStyle(.plain).padding(12).background(field)
            }
            VStack(alignment:.leading,spacing:8) {
                Text("Thời gian mỗi flow")
                HStack(spacing:10) {
                    step("minus","Giảm một phút",by:-1)
                    Spacer()
                    TextField("25",text:$durationText)
                        .font(CafeType.font(25))
                        .textFieldStyle(.plain).multilineTextAlignment(.trailing).frame(width:52)
                        .accessibilityLabel("Thời gian học mỗi flow, tính bằng phút")
                        .onChange(of:durationText) { value in
                            if let n = Int(value), (1...120).contains(n) { store.minutes = n }
                        }
                    Text("phút").foregroundStyle(Color.muted)
                    Spacer()
                    step("plus","Tăng một phút",by:1)
                }.padding(.horizontal,9).padding(.vertical,8).background(field)
                if validMinutes == nil {
                    Text("Nhập từ 1 đến 120 phút.").font(CafeType.font(12)).foregroundStyle(.red)
                }
            }
            BreakPlan(short:store.predictedBreak(flow:1),long:store.predictedBreak(flow:4))
            Button { store.start() } label: {
                Label("Bắt đầu phiên học",systemImage:"play.fill")
            }.buttonStyle(Primary()).disabled(validMinutes == nil).opacity(validMinutes == nil ? 0.5:1)
        }
    }
    private var field: some View {
        RoundedRectangle(cornerRadius:12).fill(Color.white.opacity(0.76))
            .overlay(RoundedRectangle(cornerRadius:12).stroke(Color.biscuit,lineWidth:1))
    }
    private func step(_ symbol:String,_ label:String,by delta:Int) -> some View {
        Button { editTime((validMinutes ?? store.minutes)+delta) } label: {
            Image(systemName:symbol).frame(width:30,height:30)
                .background(RoundedRectangle(cornerRadius:8).fill(Color.biscuit.opacity(0.25)))
        }.buttonStyle(.plain).accessibilityLabel(label)
    }
    private var cancelSession: some View {
        Button("Huỷ phiên") { _ = store.finishInteractively() }
            .buttonStyle(.plain).padding(.horizontal,10).padding(.vertical,6)
            .foregroundStyle(.white).background(RoundedRectangle(cornerRadius:10).fill(Color(red:0.68,green:0.16,blue:0.18)))
    }
    private func running(_ s:CafeSnapshot) -> some View {
        VStack(alignment:.leading,spacing:10) {
            title(store.sessionName).lineLimit(2)
            Label(s.resting ? "Flow \(s.flow) · Đang nghỉ" : "Flow \(s.flow)",systemImage:s.resting ? "leaf":"pencil")
                .foregroundStyle(Color.sea)
            Text(s.clock).font(CafeType.font(50))
            ProgressView(value:min(1,Double(s.elapsed)/Double(s.target))).tint(Color.sea)
            if store.paused {
                Button("Quay trở lại pha") {store.togglePause()}.buttonStyle(Primary())
                cancelSession
            } else if s.awaiting {
                Text(s.prompt).font(CafeType.font(16))
                Button(s.action) { store.confirm() }.buttonStyle(Primary())
            } else {
                Text(store.overlayEnabled ? "Chibi sẽ nhắc khi đến giờ." : "Xác nhận chuyển pha tại cửa sổ này.").foregroundStyle(Color.muted)
            }
            Divider()
            metric("Tổng thời gian học",duration(s.study))
            metric("Tổng thời gian nghỉ",duration(s.rest))
            if !store.paused {Button("Tạm dừng pha"){store.togglePause()}.buttonStyle(.bordered)}
        }
    }
    private func metric(_ label:String,_ value:String) -> some View {
        HStack { Text(label).foregroundStyle(Color.muted); Spacer(); Text(value) }
    }
    private func summary(_ r:Recap) -> some View {
        VStack(alignment:.leading,spacing:17) {
            Image(systemName:"cup.and.saucer.fill").font(CafeType.font(30)).foregroundStyle(Color.sea)
            title("Tổng kết phiên")
            Text(r.name).font(CafeType.font(16)).lineLimit(2)
            Divider()
            metric("Đã học",duration(r.study))
            metric("Đã nghỉ",duration(r.rest))
            metric("Tổng thời gian",duration(r.study+r.rest))
            metric("Flow đã sang nghỉ",String(r.completed))
            Button("Tạo phiên mới") { store.newSession() }.buttonStyle(Primary())
        }
    }
}

struct CompanionBubbles: View {
    @ObservedObject var store: SessionStore
    var body: some View {
        if let s = store.snapshot {
            VStack(spacing:0) {
                VStack(spacing:5) {
                    Text(store.paused ? "Tạm dừng" : s.awaiting ? s.prompt : s.resting ? s.phaseTitle : store.sessionName).lineLimit(2)
                        .font(CafeType.font(s.awaiting ? 18:12))
                    Text(s.clock).font(CafeType.font(s.awaiting ? 16:21))
                    if s.awaiting && !store.paused {
                        Button(s.action) { store.confirm() }.buttonStyle(Primary())
                    }
                }.padding(.horizontal,12).padding(.vertical,8)
                    .frame(width:s.awaiting || !s.resting ? 184:115)
                    .background(RoundedRectangle(cornerRadius:16).fill(Color.cream))
                    .overlay(RoundedRectangle(cornerRadius:16).stroke(Color.biscuit))
                chatBubble
                if store.notesEnabled && (store.offerReview || store.reviewAfterTransition != nil) {
                    VStack {
                        Text("Xem ghi chú của pha này?")
                        HStack {
                            Button("Xem"){store.openNotes(phase:store.reviewAfterTransition ?? store.phaseKey);store.reviewAfterTransition=nil}
                            Button("Để sau"){store.reviewAfterTransition=nil;store.offerReview=false}
                        }
                    }.padding(8).background(RoundedRectangle(cornerRadius:12).fill(Color.cream))
                }
                Triangle().fill(Color.cream).frame(width:15,height:8)
            }.font(CafeType.font(14)).foregroundStyle(Color.ink).preferredColorScheme(.light)
        } else {chatBubble.foregroundStyle(Color.ink).font(CafeType.font(14))}
    }
    @ViewBuilder private var chatBubble:some View {
                if let chat=store.chat {
                    BubbleEntrance {
                        Button {store.dismissChat()} label:{Text(chat).lineLimit(5).padding(8).frame(maxWidth:210)
                            .background(RoundedRectangle(cornerRadius:12).fill(Color.cream))}
                            .buttonStyle(.plain).help("Đóng lời nhắn")
                    }.id(chat)
                }
    }
}
private struct Triangle: Shape {
    func path(in rect:CGRect) -> Path {
        Path { p in p.move(to:.zero); p.addLine(to:CGPoint(x:rect.width,y:0))
            p.addLine(to:CGPoint(x:rect.midX,y:rect.height)); p.closeSubpath() }
    }
}

/// A few small bubbles precede the message. Its full layout is reserved throughout.
struct BubbleEntrance<Content:View>:View {
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var step=0
    @ViewBuilder let content:()->Content
    var body:some View {
        content().opacity(step==4 || reduced ? 1:0)
            .scaleEffect(step==4 || reduced ? 1:0.92,anchor:.bottom)
            .overlay {
                if step<4 && !reduced {
                    HStack(spacing:5) { ForEach(0..<3) { i in
                        Circle().fill(Color.cream).overlay(Circle().stroke(Color.biscuit))
                            .frame(width:CGFloat(7+i*3),height:CGFloat(7+i*3))
                            .opacity(i<step ? 1:0)
                    }}
                }
            }
            .task {
                guard !reduced else {return}
                for index in 1...4 {
                    withAnimation(.easeInOut(duration:0.17)){ step=index }
                    do {try await Task.sleep(nanoseconds:190_000_000)} catch {return}
                }
            }
    }
}

struct ReminderBubble:View {
    @ObservedObject var store:SessionStore
    let note:PhaseNote
    var body:some View {
        BubbleEntrance {
            VStack(spacing:5) {
                Text("Nhắc việc").font(CafeType.font(13))
                ScrollView {Text(note.task).font(CafeType.font(17)).fixedSize(horizontal:false,vertical:true)}
                    .frame(height:40)
                Button("Đã xem"){store.acknowledge(note.id)}.buttonStyle(Primary())
            }.padding(9).frame(width:200).foregroundStyle(Color.ink)
                .background(RoundedRectangle(cornerRadius:16).fill(Color.cream))
        }.id(note.id)
    }
}
