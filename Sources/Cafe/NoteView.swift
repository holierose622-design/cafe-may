import SwiftUI

struct NoteView: View {
    @ObservedObject var store:SessionStore
    let close:()->Void
    @FocusState private var writing:Bool
    @State private var folders=[SessionFolder]()
    @State private var selected:UUID?
    @State private var naming=false
    @State private var folderName=""
    @State private var deletion:PhaseNote?
    @State private var deleting=false
    private var folder:SessionFolder? {folders.first {$0.id==selected}}
    @State private var text=""
    @State private var task=""
    @State private var day=""
    @State private var error=""
    @State private var alarm=false
    @State private var editDay=false
    @State private var time=Date().addingTimeInterval(300)

    private var formatter:DateFormatter {
        let f=DateFormatter()
        f.locale=Locale(identifier:"en_US_POSIX"); f.calendar=Calendar(identifier:.gregorian)
        f.dateFormat="dd/MM/yyyy"; f.isLenient=false
        return f
    }
    private var notes:[PhaseNote] {
        if let selected {return folders.first {$0.id==selected}?.notes ?? []}
        return store.drafts.filter {store.phaseFilter == nil || $0.phase == store.phaseFilter}
    }
    var body:some View {
        VStack(alignment:.leading,spacing:12) {
            HStack {Text("Ghi chú").font(CafeType.font(25));Spacer();Button("Xong"){close()} }
            if !store.overlayEnabled, let note=store.reminders.first { ReminderBubble(store:store,note:note) }
            Picker("Thư mục",selection:$selected) {
                Text(store.snapshot == nil ? "Chọn thư mục khi lưu" : "Phiên hiện tại").tag(nil as UUID?)
                ForEach(folders) { folder in
                    Text(folder.name+" · "+folder.created.formatted(date:.abbreviated,time:.shortened)).tag(Optional(folder.id))
                }
            }
            if folder != nil {Button("Xoá thư mục…",role:.destructive){deletion=nil;deleting=true}}
            if selected == nil,let phase=store.phaseFilter {
                HStack {Text(phase);Spacer();Button("Xem cả phiên"){store.phaseFilter=nil}}
            }
            ScrollView {
                VStack(alignment:.leading,spacing:8) {
                    if notes.isEmpty {Text("Chưa có ghi chú").foregroundStyle(.secondary)}
                    ForEach(notes) { note in
                        VStack(alignment:.leading,spacing:3) {
                            HStack {Text(note.phase);Spacer()
                                Button {deletion=note;deleting=true} label:{Image(systemName:"trash")}.accessibilityLabel("Xoá ghi chú")
                            }.font(CafeType.font(12)).foregroundStyle(.secondary)
                            if !note.text.isEmpty {Text(note.text).textSelection(.enabled)}
                            if let date=note.alarm {
                                Label(note.task+" · "+formatter.string(from:date)+" "+date.formatted(date:.omitted,time:.shortened),systemImage:"alarm")
                            }
                        }; Divider()
                    }
                }.frame(maxWidth:.infinity,alignment:.leading)
            }.frame(minHeight:75,maxHeight:150)
            if selected == nil || store.snapshot == nil {
                TextField("Viết ghi chú…",text:$text,axis:.vertical).lineLimit(2...4).focused($writing)
                HStack {
                    Button {alarm.toggle()} label:{Label("Nhắc việc",systemImage:alarm ? "alarm.fill":"alarm")}
                    if alarm {
                        DatePicker("Giờ",selection:$time,displayedComponents:.hourAndMinute).labelsHidden()
                        if editDay {TextField("dd/mm/yyyy",text:$day).frame(width:95)}
                        else {Button(day){editDay=true}.help("Đổi ngày (dd/mm/yyyy)")}
                    }
                }
                if alarm {TextField("Tên việc cần làm",text:$task)}
                Button("Thêm ghi chú"){add()}.buttonStyle(Primary())
                    .disabled(alarm ? task.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty : text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            if !error.isEmpty {Text(error).foregroundStyle(.red)}
            if let message=store.settingsError {Text(message).foregroundStyle(.red)}
        }.font(CafeType.font(15)).padding(20).frame(width:440).background(Color.cream)
            .onAppear {
                writing=true
                day=formatter.string(from:time)
                do {folders=try store.notebook.folders()}
                catch {self.error=error.localizedDescription}
            }
            .alert("Lưu vào thư mục",isPresented:$naming) {
                TextField("Tên thư mục",text:$folderName)
                Button("Huỷ",role:.cancel){}
                Button("Lưu"){add(named:folderName)}
                    .disabled(folderName.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty)
            }
            .alert(deletion == nil ? "Xoá thư mục và toàn bộ ghi chú?" : "Xoá ghi chú?",isPresented:$deleting) {
                Button("Huỷ",role:.cancel){}
                Button("Xoá",role:.destructive){
                    do {
                        if let deletion {try store.deleteNote(deletion,folder:folder)}
                        else if let folder {try store.deleteFolder(folder);selected=nil}
                        folders=try store.notebook.folders()
                    } catch {self.error=error.localizedDescription}
                }
            } message:{Text("Các nhắc việc tương ứng cũng sẽ được xoá.")}
    }
    private func add(named:String?=nil) {
        var date:Date?
        if alarm {
            guard let parsed=formatter.date(from:day),formatter.string(from:parsed)==day,
                  let combined=Calendar.current.date(bySettingHour:Calendar.current.component(.hour,from:time),
                      minute:Calendar.current.component(.minute,from:time),second:0,of:parsed),
                  combined>Date() else {error="Chọn giờ trong tương lai và nhập ngày theo dd/mm/yyyy.";return}
            date=combined
        }
        let body=text.trimmingCharacters(in:.whitespacesAndNewlines)
        if store.snapshot==nil {
            guard let named else {folderName=folder?.name ?? "";naming=true;return}
            let name=named.trimmingCharacters(in:.whitespacesAndNewlines)
            guard !name.isEmpty else {return}
            do {
                folders=try store.notebook.folders()
                let target=(folder?.name==name ? folder:nil) ?? folders.first {$0.name==name}
                    ?? SessionFolder(name:name,created:Date(),notes:[])
                try store.addFiledNote(text:body,task:alarm ? task:"",alarm:date,folder:target)
                folders=try store.notebook.folders()
                selected=target.id
            } catch {self.error=error.localizedDescription;return}
        } else if !store.addNote(text:body,task:alarm ? task:"",alarm:date){return}
        text=""; task=""; alarm=false; editDay=false; error=""
    }
}
