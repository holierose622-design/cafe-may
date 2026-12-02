import SwiftUI

struct CafeSettings: View {
    @ObservedObject var store: SessionStore
    @Environment(\.dismiss) private var dismiss
    @State private var intervalText=""

    var body: some View {
        ScrollView { VStack(alignment:.leading,spacing:18) {
            Text("Cài đặt").font(CafeType.font(28))
            Toggle("Hiện chibi trên desktop",isOn:$store.showOverlay)
                .toggleStyle(.switch)
            Divider()
            Toggle("Chế độ trợ lý",isOn:$store.assistant)
            if store.assistant {
                Picker("Nhấp đúp chibi",selection:$store.petAction) {
                    ForEach(PetAction.allCases,id:\.self){Text($0.rawValue).tag($0)}
                }
            }
            Divider()
            Text("Thời gian nghỉ").font(CafeType.font(19))
            Picker("Cách tính giờ nghỉ",selection:$store.manualBreaks) {
                Text("Tự động").tag(false)
                Text("Tự đặt").tag(true)
            }.pickerStyle(.segmented).labelsHidden()
            if store.manualBreaks {
                Stepper("Nghỉ ngắn · \(store.shortBreak) phút",value:$store.shortBreak,in:1...120)
                Stepper("Nghỉ dài · \(store.longBreak) phút",value:$store.longBreak,in:1...120)
            } else {
                Text("Tính theo thời gian thực học. Nghỉ dài sau mỗi 4 flow.")
                    .foregroundStyle(Color.muted)
            }
            Divider()
            Toggle("Ghi chú và báo thức",isOn:$store.notesEnabled)
            if store.notesEnabled && !store.ledger.isEmpty {
                Button("Kiểm tra quyền nhắc khi thoát app"){store.alarmsChanged?(store.ledger,true)}
            }
            Toggle("Lời nhắn của chibi",isOn:$store.chatEnabled)
            if store.chatEnabled {
                HStack {
                    Text("Mỗi")
                    TextField("Phút",text:$intervalText).frame(width:44)
                        .accessibilityLabel("Khoảng cách giữa các câu thoại")
                        .onAppear {intervalText=String(store.chatMinutes)}
                        .onChange(of:intervalText) { value in
                            if let n=Int(value), (1...120).contains(n), n != store.chatMinutes {store.chatMinutes=n}
                        }
                    Text("phút")
                    Stepper("Khoảng cách",value:$store.chatMinutes,in:1...120).labelsHidden()
                        .onChange(of:store.chatMinutes) {intervalText=String($0)}
                }
                if !(1...120).contains(Int(intervalText) ?? 0) {
                    Text("Nhập 1 đến 120 phút. Đang dùng "+String(store.chatMinutes)+" phút.").foregroundStyle(.secondary)
                }
                Picker("Thứ tự",selection:$store.randomChat) {
                    Text("Luân phiên").tag(false); Text("Ngẫu nhiên").tag(true)
                }.pickerStyle(.segmented)
                ForEach(store.lines.indices,id:\.self) { i in
                    HStack {
                        TextField("Câu thoại",text:Binding(get:{store.lines.indices.contains(i) ? store.lines[i] : ""},set:{v in
                            if store.lines.indices.contains(i){store.lines[i]=v}
                        }))
                        if store.lines.count>1 {Button {store.lines.remove(at:i)} label:{Image(systemName:"minus.circle")}}
                    }
                }
                Button {store.lines.append("")} label:{Label("Thêm câu",systemImage:"plus")}
                Toggle("Làm tối màn hình khi chibi nói",isOn:$store.spotlight)
            }
            if store.snapshot != nil {
                Text("Thay đổi áp dụng từ lần nghỉ kế tiếp.").font(CafeType.font(13))
            }
            if let error = store.settingsError { Text(error).foregroundStyle(.red) }
            HStack {
                Button("Mặc định") { store.manualBreaks = false }
                    .help("Dùng thuật toán tính giờ nghỉ")
                Spacer()
                Button("Xong") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.font(CafeType.font(15)).foregroundStyle(Color.ink)
            .padding(24).frame(width:350) }.frame(width:350,height:400).background(Color.cream).preferredColorScheme(.light)
    }
}
