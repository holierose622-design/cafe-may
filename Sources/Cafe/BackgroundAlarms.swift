import UserNotifications

@MainActor
final class BackgroundAlarms:NSObject, UNUserNotificationCenterDelegate {
    private let center=UNUserNotificationCenter.current()
    private var items=[PhaseNote]()
    private var revision=0
    private var working=false
    private var ask=false
    var onError:((String)->Void)?

    private var onIdle:(()->Void)?
    func finishPending(_ completion:@escaping ()->Void)->Bool {
        guard working else {return false}
        onIdle=completion
        return true
    }
    func install(){center.delegate=self}
    func update(_ notes:[PhaseNote],requestPermission:Bool) {
        items=notes
        revision += 1
        ask = ask || requestPermission
        guard !working else {return}
        working=true
        Task {
            repeat {
                let version=revision
                do {try await reconcile()} catch {onError?(error.localizedDescription)}
                if version==revision {break}
            } while true
            working=false
            onIdle?()
            onIdle=nil
        }
    }
    private func reconcile() async throws {
        let askNow=ask
        ask=false
        let settings=await center.notificationSettings()
        var allowed=settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional
        if askNow && settings.authorizationStatus == .notDetermined {
            allowed=try await center.requestAuthorization(options:[.alert,.sound])
        }
        if askNow && !allowed {
            onError?("Để nhắc khi thoát Café Mây, hãy bật thông báo cho ứng dụng trong Cài đặt hệ thống.")
        }
        let prefix="cafe-task-"
        let pending=await center.pendingNotificationRequests()
        let future=items.filter {($0.alarm ?? .distantPast)>Date()}
        let desired=Set(future.map {prefix+$0.id.uuidString})
        let existing=Set(pending.map(\.identifier))
        center.removePendingNotificationRequests(withIdentifiers:existing.filter {$0.hasPrefix(prefix) && !desired.contains($0)})
        let active=Set(items.map {prefix+$0.id.uuidString})
        let delivered=await center.deliveredNotifications()
        center.removeDeliveredNotifications(withIdentifiers:delivered.map(\.request.identifier).filter {$0.hasPrefix(prefix) && !active.contains($0)})
        guard allowed else {return}
        for note in future {
            let id=prefix+note.id.uuidString
            guard !existing.contains(id),let date=note.alarm,date>Date() else {continue}
            let content=UNMutableNotificationContent()
            content.title="Café Mây · Nhắc việc"
            content.body=note.task
            content.sound = .default
            let trigger=UNTimeIntervalNotificationTrigger(timeInterval:max(1,date.timeIntervalSinceNow),repeats:false)
            try await center.add(UNNotificationRequest(identifier:id,content:content,trigger:trigger))
        }
    }
    nonisolated func userNotificationCenter(_ center:UNUserNotificationCenter,willPresent notification:UNNotification,
                                           withCompletionHandler completion:@escaping (UNNotificationPresentationOptions)->Void) {
        completion([])
    }
}
