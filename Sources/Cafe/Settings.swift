import SwiftUI

private enum SettingsPage:String,CaseIterable {
    case session="Phiên học", companion="Chibi", sites="Trang web", notes="Ghi chú"
}

struct CafeSettings:View {
    @ObservedObject var store:SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var page=SettingsPage.session
    @State private var addingSite=false
    @State private var intervalText=""

    var body:some View {
        VStack(alignment:.leading,spacing:14){
            HStack {
                Text("Cài đặt").font(CafeType.font(26))
                Spacer()
                Button("Xong"){dismiss()}.keyboardShortcut(.cancelAction)
            }
            Picker("Nhóm cài đặt",selection:$page){
                ForEach(SettingsPage.allCases,id:\.self){Text($0.rawValue).tag($0)}
            }.pickerStyle(.segmented).labelsHidden()
            Divider()
            ScrollView {
                VStack(alignment:.leading,spacing:14){
                    switch page {
                    case .session:session
                    case .companion:companion
                    case .sites:sites
                    case .notes:notes
                    }
                }.frame(maxWidth:.infinity,alignment:.leading).padding(.bottom,8)
            }.id(page)
            if let error=store.settingsError {Text(error).foregroundStyle(.red)}
        }
        .font(CafeType.font(15)).foregroundStyle(Color.ink).tint(Color.sea)
        .padding(20).frame(width:460,height:390).background(Color.cream).preferredColorScheme(.light)
    }

    private var session:some View {
        VStack(alignment:.leading,spacing:12){
            Text("Thời gian nghỉ").font(CafeType.font(19))
            Picker("Thời gian nghỉ",selection:$store.manualBreaks){
                Text("Tự động (mặc định)").tag(false)
                Text("Tự đặt").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            if store.manualBreaks {
                Stepper("Nghỉ ngắn · \(store.shortBreak) phút",value:$store.shortBreak,in:1...120)
                Stepper("Nghỉ dài · \(store.longBreak) phút",value:$store.longBreak,in:1...120)
            } else {
                Text("Tính theo thời gian thực học. Nghỉ dài sau mỗi 4 flow.").foregroundStyle(Color.muted)
            }
            if store.snapshot != nil {
                Text("Thay đổi áp dụng từ lần nghỉ kế tiếp.").font(CafeType.font(13))
            }
            Divider()
            Toggle("Phát chuông khi đến giờ học hoặc nghỉ",isOn:$store.chimesEnabled)
        }
    }

    @ViewBuilder private var companion:some View {
        Text("Hiển thị trên desktop").font(CafeType.font(19))
        Picker("Hiển thị chibi",selection:$store.companionMode){
            ForEach(CompanionMode.allCases,id:\.self){Text($0.rawValue).tag($0)}
        }.pickerStyle(.segmented).labelsHidden()
        switch store.companionMode {
        case .hidden:Text("Bạn vẫn có thể xác nhận chuyển pha trong cửa sổ quán.").foregroundStyle(Color.muted)
        case .session:Text("Chibi xuất hiện khi có phiên học hoặc nhắc việc đến hạn.").foregroundStyle(Color.muted)
        case .assistant:
            Text("Chibi ở trên desktop cả khi chưa bắt đầu phiên.").foregroundStyle(Color.muted)
            Picker("Nhấp đúp để mở",selection:$store.petAction){
                ForEach(store.actions,id:\.self){Text(store.title(for:$0)).tag($0)}
            }
        }
        if store.overlayEnabled {
            Divider()
            Toggle("Lời nhắn định kỳ",isOn:$store.chatEnabled).toggleStyle(.switch)
            if store.chatEnabled {chatOptions.padding(.leading,12)}
        }
    }

    private var chatOptions:some View {
        VStack(alignment:.leading,spacing:10){
            HStack {
                Text("Nhắc mỗi")
                TextField("Phút",text:$intervalText).frame(width:48)
                    .accessibilityLabel("Khoảng cách giữa các lời nhắn")
                    .onAppear {intervalText=String(store.chatMinutes)}
                    .onChange(of:intervalText){text in
                        if let n=Int(text),(1...120).contains(n),store.chatMinutes != n {store.chatMinutes=n}
                    }
                Text("phút")
            }
            if !(1...120).contains(Int(intervalText) ?? 0) {
                Text("Nhập từ 1 đến 120 phút. Hiện đang dùng \(store.chatMinutes) phút.").foregroundStyle(Color.muted)
            }
            ForEach(store.lines.indices,id:\.self){i in
                HStack {
                    TextField("Câu thoại",text:Binding(get:{store.lines.indices.contains(i) ? store.lines[i] : ""},set:{value in
                        if store.lines.indices.contains(i) {store.lines[i]=value}
                    }))
                    if store.lines.count>1 {
                        Button {store.lines.remove(at:i)} label:{Image(systemName:"minus.circle")}
                            .accessibilityLabel("Xoá câu thoại \(i+1)")
                    }
                }
            }
            Button {store.lines.append("")} label:{Label("Thêm câu thoại",systemImage:"plus")}
            if store.lines.count>1 {
                Picker("Thứ tự phát",selection:$store.randomChat){
                    Text("Luân phiên").tag(false)
                    Text("Ngẫu nhiên").tag(true)
                }
            }
            Toggle("Làm tối màn hình khi chibi nói",isOn:$store.spotlight)
        }
    }

    @ViewBuilder private var sites:some View {
        HStack {
            Text("Trang web đã lưu").font(CafeType.font(19))
            Spacer()
            Button {addingSite.toggle()} label:{
                Label(addingSite ? "Huỷ" : "Thêm web",systemImage:addingSite ? "xmark" : "plus")
            }
        }
        if addingSite {
            SiteEntry(store:store,showsTitle:false){_ in addingSite=false}
            Divider()
        } else if store.sites.isEmpty {
            Text("Chưa có trang web tự thêm.").foregroundStyle(Color.muted)
        }
        ForEach(store.sites,id:\.url){site in
            HStack {
                VStack(alignment:.leading,spacing:2){
                    Text(site.name).lineLimit(1)
                    Text(site.url.absoluteString).font(CafeType.font(12))
                        .foregroundStyle(.secondary).lineLimit(1).truncationMode(.middle)
                }
                Spacer()
                Button(role:.destructive){store.removeSite(site)} label:{Image(systemName:"trash")}
                    .help("Xoá "+site.name).accessibilityLabel("Xoá "+site.name)
            }
        }
    }

    @ViewBuilder private var notes:some View {
        Toggle("Ghi chú và nhắc việc",isOn:$store.notesEnabled).toggleStyle(.switch)
        if store.notesEnabled {
            Text("Mở ghi chú từ biểu tượng ở góc phải cửa sổ quán hoặc menu của chibi.").foregroundStyle(Color.muted)
            if !store.ledger.isEmpty {
                Button("Kiểm tra quyền nhắc khi thoát app"){store.alarmsChanged?(store.ledger,true)}
            }
        }
    }
}

struct SiteEntry:View {
    let store:SessionStore
    var showsTitle=true
    let saved:(PetAction)->Void
    @State private var name=""
    @State private var address=""
    @State private var message=""
    var body:some View {
        VStack(alignment:.leading,spacing:6) {
            if showsTitle {Text("Trang web của bạn").font(CafeType.font(17))}
            TextField("Tên nút",text:$name)
            HStack {
                TextField("Đường dẫn web",text:$address).onSubmit {add()}
                Button("Lưu"){add()}.disabled(name.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty || address.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            if !message.isEmpty {Text(message).font(CafeType.font(13))}
        }
    }
    private func add(){
        do {
            let site=try store.addSite(address,name:name)
            message="Đã lưu "+store.title(for:site)
            name=""
            address=""
            saved(site)
        } catch {message=error.localizedDescription}
    }
}
