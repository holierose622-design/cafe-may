use std::path::PathBuf;
use windows_sys::Win32::{Media::Audio::*, System::WindowsProgramming::QueryUnbiasedInterruptTime};
pub fn data_dir() -> std::io::Result<PathBuf> {
    std::env::var_os("LOCALAPPDATA")
        .map(|p| PathBuf::from(p).join("CafeMay"))
        .ok_or_else(|| std::io::Error::other("Không tìm thấy LocalAppData."))
}
pub fn awake_ms() -> u64 {
    let mut ticks = 0;
    unsafe { QueryUnbiasedInterruptTime(&mut ticks) };
    ticks / 10_000
}
pub fn chime(resting: bool) {
    static SHORT: &[u8] = include_bytes!("../../Assets/rest.wav");
    static LONG: &[u8] = include_bytes!("../../Assets/return.wav");
    let data = if resting { LONG } else { SHORT };
    unsafe {
        PlaySoundW(
            data.as_ptr().cast(),
            std::ptr::null_mut(),
            SND_MEMORY | SND_ASYNC | SND_NODEFAULT,
        );
    }
}
pub fn reduced_motion() -> bool {
    use windows_sys::Win32::UI::WindowsAndMessaging::{
        SystemParametersInfoW, SPI_GETCLIENTAREAANIMATION,
    };
    let mut enabled = 1i32;
    unsafe {
        SystemParametersInfoW(
            SPI_GETCLIENTAREAANIMATION,
            0,
            (&mut enabled as *mut i32).cast(),
            0,
        );
    }
    enabled == 0
}
fn wide(s: &str) -> Vec<u16> {
    s.encode_utf16().chain([0]).collect()
}
pub fn window(title: &str) -> Option<windows_sys::Win32::Foundation::HWND> {
    use windows_sys::Win32::UI::WindowsAndMessaging::{FindWindowW, GetWindowThreadProcessId};
    let hwnd = unsafe { FindWindowW(std::ptr::null(), wide(title).as_ptr()) };
    let mut pid = 0;
    unsafe { GetWindowThreadProcessId(hwnd, &mut pid) };
    (!hwnd.is_null() && pid == std::process::id()).then_some(hwnd)
}
fn task_command() -> std::process::Command {
    use std::os::windows::process::CommandExt;
    let dir = std::env::var_os("SystemRoot").unwrap_or_else(|| r"C:\Windows".into());
    let mut c =
        std::process::Command::new(PathBuf::from(dir).join("System32").join("schtasks.exe"));
    c.creation_flags(0x08000000);
    c
}
pub fn schedule(note: &crate::model::Note) -> Result<(), String> {
    use chrono::{Local, TimeZone};
    let at = note
        .alarm
        .and_then(|t| Local.timestamp_opt(t, 0).single())
        .ok_or("Giờ nhắc không hợp lệ.")?;
    let path = std::env::current_exe().map_err(|e| e.to_string())?;
    let exe = path
        .to_string_lossy()
        .replace('&', "&amp;")
        .replace('<', "&lt;")
        .replace('>', "&gt;");
    let start = at.to_rfc3339_opts(chrono::SecondsFormat::Secs, false);
    let end = (at + chrono::Duration::days(7)).to_rfc3339_opts(chrono::SecondsFormat::Secs, false);
    let id = note.id;
    let xml = format!(
        r#"<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.2" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
<Triggers><TimeTrigger><StartBoundary>{start}</StartBoundary><EndBoundary>{end}</EndBoundary><Enabled>true</Enabled></TimeTrigger></Triggers>
<Principals><Principal id="User"><LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>
<Settings><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><StartWhenAvailable>true</StartWhenAvailable><DeleteExpiredTaskAfter>PT1H</DeleteExpiredTaskAfter></Settings>
<Actions Context="User"><Exec><Command>{exe}</Command><Arguments>--remind {id}</Arguments></Exec></Actions></Task>"#
    );
    let file = std::env::temp_dir().join(format!("cafe-may-{}.xml", uuid::Uuid::new_v4()));
    let data: Vec<u8> = std::iter::once(0xfeffu16)
        .chain(xml.encode_utf16())
        .flat_map(u16::to_le_bytes)
        .collect();
    std::fs::write(&file, data).map_err(|e| e.to_string())?;
    let result = task_command()
        .args(["/Create", "/F", "/TN", &format!("CafeMay-{id}"), "/XML"])
        .arg(&file)
        .output();
    let _ = std::fs::remove_file(file);
    let out = result.map_err(|e| e.to_string())?;
    if out.status.success() {
        Ok(())
    } else {
        Err(format!(
            "Đã lưu nhắc trong quán. Windows chưa đăng ký được lịch khi thoát: {}",
            String::from_utf8_lossy(&out.stderr).trim()
        ))
    }
}
pub fn cancel(id: uuid::Uuid) {
    std::thread::spawn(move || {
        let _ = task_command()
            .args(["/Delete", "/F", "/TN", &format!("CafeMay-{id}")])
            .output();
    });
}
pub fn remind(id: uuid::Uuid) {
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    if unsafe { !FindWindowW(std::ptr::null(), wide("Café Mây").as_ptr()).is_null() } {
        return;
    }
    let Ok(root) = data_dir() else { return };
    let Ok(saved) = (crate::model::Files { root }).load() else {
        return;
    };
    if !saved.prefs.notes {
        return;
    }
    if let Some(n) = saved.alarms.iter().find(|n| {
        n.id == id
            && n.alarm
                .is_some_and(|t| t <= chrono::Local::now().timestamp())
    }) {
        if !system_reminder(&n.task) {
            unsafe {
                MessageBoxW(
                    std::ptr::null_mut(),
                    wide(&n.task).as_ptr(),
                    wide("Café Mây · Nhắc việc").as_ptr(),
                    MB_OK | MB_ICONINFORMATION | MB_SETFOREGROUND,
                );
            }
        }
    }
}
pub fn work_area(title: &str, scale: f32) -> eframe::egui::Rect {
    use windows_sys::Win32::Graphics::Gdi::*;
    let hwnd = window(title).unwrap_or(std::ptr::null_mut());
    let mut info = MONITORINFO {
        cbSize: std::mem::size_of::<MONITORINFO>() as u32,
        ..unsafe { std::mem::zeroed() }
    };
    unsafe {
        GetMonitorInfoW(MonitorFromWindow(hwnd, MONITOR_DEFAULTTOPRIMARY), &mut info);
    }
    let r = info.rcWork;
    eframe::egui::Rect::from_min_max(
        eframe::egui::pos2(r.left as f32 / scale, r.top as f32 / scale),
        eframe::egui::pos2(r.right as f32 / scale, r.bottom as f32 / scale),
    )
}

// A click-through black layer behind the pet spans the full virtual desktop.
#[derive(Default)]
pub struct Shade(windows_sys::Win32::Foundation::HWND);
impl Shade {
    pub fn update(&mut self, enabled: bool) {
        use windows_sys::Win32::UI::WindowsAndMessaging::*;
        if !enabled {
            if !self.0.is_null() {
                unsafe { DestroyWindow(self.0) };
                self.0 = std::ptr::null_mut();
            }
            return;
        }
        if !self.0.is_null() {
            return;
        }
        let Some(pet) = window("Café Mây · Chibi") else {
            return;
        };
        unsafe {
            let x = GetSystemMetrics(SM_XVIRTUALSCREEN);
            let y = GetSystemMetrics(SM_YVIRTUALSCREEN);
            let w = GetSystemMetrics(SM_CXVIRTUALSCREEN);
            let h = GetSystemMetrics(SM_CYVIRTUALSCREEN);
            let hwnd = CreateWindowExW(
                WS_EX_LAYERED
                    | WS_EX_TRANSPARENT
                    | WS_EX_NOACTIVATE
                    | WS_EX_TOOLWINDOW
                    | WS_EX_TOPMOST,
                wide("STATIC").as_ptr(),
                std::ptr::null(),
                WS_POPUP | 4,
                x,
                y,
                w,
                h,
                std::ptr::null_mut(),
                std::ptr::null_mut(),
                std::ptr::null_mut(),
                std::ptr::null(),
            );
            if hwnd.is_null() {
                return;
            }
            // SS_BLACKRECT uses the system black brush. Insert behind the pet and keep its bubbles above it.
            SetLayeredWindowAttributes(hwnd, 0, 140, LWA_ALPHA);
            SetWindowPos(hwnd, pet, x, y, w, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
            for title in ["Café Mây · Đồng hồ", "Café Mây · Tác vụ"] {
                if let Some(panel) = window(title) {
                    SetWindowPos(
                        panel,
                        HWND_TOPMOST,
                        0,
                        0,
                        0,
                        0,
                        SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE,
                    );
                }
            }
            self.0 = hwnd;
        }
    }
}
impl Drop for Shade {
    fn drop(&mut self) {
        self.update(false)
    }
}

pub struct Instance(windows_sys::Win32::Foundation::HANDLE);
impl Instance {
    pub fn start() -> std::io::Result<Option<Self>> {
        use windows_sys::Win32::{
            Foundation::*, System::Threading::CreateMutexW, UI::WindowsAndMessaging::*,
        };
        unsafe {
            let h = CreateMutexW(
                std::ptr::null(),
                0,
                wide(r"Local\CafeMay.Desktop.1").as_ptr(),
            );
            if h.is_null() {
                return Err(std::io::Error::last_os_error());
            }
            if GetLastError() == ERROR_ALREADY_EXISTS {
                CloseHandle(h);
                let desk = FindWindowW(std::ptr::null(), wide("Café Mây").as_ptr());
                if !desk.is_null() {
                    ShowWindow(desk, SW_RESTORE);
                    SetForegroundWindow(desk);
                }
                Ok(None)
            } else {
                Ok(Some(Self(h)))
            }
        }
    }
}
impl Drop for Instance {
    fn drop(&mut self) {
        unsafe {
            windows_sys::Win32::Foundation::CloseHandle(self.0);
        }
    }
}
pub fn startup_error(msg: &str) {
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    unsafe {
        MessageBoxW(
            std::ptr::null_mut(),
            wide(msg).as_ptr(),
            wide("Café Mây").as_ptr(),
            MB_OK | MB_ICONERROR,
        );
    }
}
pub fn double_click_delay() -> std::time::Duration {
    std::time::Duration::from_millis(unsafe {
        windows_sys::Win32::UI::Input::KeyboardAndMouse::GetDoubleClickTime()
    } as u64)
}
// This short-lived process is started by Task Scheduler only when a reminder is due.
fn system_reminder(text: &str) -> bool {
    use windows_sys::Win32::UI::{Shell::*, WindowsAndMessaging::*};
    unsafe {
        let hwnd = CreateWindowExW(
            0,
            wide("STATIC").as_ptr(),
            std::ptr::null(),
            0,
            0,
            0,
            0,
            0,
            HWND_MESSAGE,
            std::ptr::null_mut(),
            std::ptr::null_mut(),
            std::ptr::null(),
        );
        if hwnd.is_null() {
            return false;
        }
        let mut icon: NOTIFYICONDATAW = std::mem::zeroed();
        icon.cbSize = std::mem::size_of_val(&icon) as u32;
        icon.hWnd = hwnd;
        icon.uID = 1;
        icon.hIcon = LoadIconW(std::ptr::null_mut(), IDI_INFORMATION);
        icon.uFlags = NIF_ICON | NIF_MESSAGE | NIF_TIP;
        icon.uCallbackMessage = WM_APP + 1;
        copy_label(&mut icon.szTip, "Café Mây");
        let added = Shell_NotifyIconW(NIM_ADD, &icon) != 0;
        let mut delivered = false;
        if added {
            icon.uFlags = NIF_INFO;
            copy_label(&mut icon.szInfoTitle, "Café Mây · Nhắc việc");
            copy_label(&mut icon.szInfo, text);
            icon.dwInfoFlags = NIIF_INFO;
            delivered = Shell_NotifyIconW(NIM_MODIFY, &icon) != 0;
            if delivered && SetTimer(hwnd, 1, 30_000, None) != 0 {
                let mut msg: MSG = std::mem::zeroed();
                while GetMessageW(&mut msg, hwnd, 0, 0) > 0 {
                    if msg.message == WM_TIMER
                        || msg.message == icon.uCallbackMessage
                            && matches!(
                                msg.lParam as u32,
                                NIN_BALLOONHIDE | NIN_BALLOONTIMEOUT | NIN_BALLOONUSERCLICK
                            )
                    {
                        break;
                    }
                    TranslateMessage(&msg);
                    DispatchMessageW(&msg);
                }
                KillTimer(hwnd, 1);
            }
            Shell_NotifyIconW(NIM_DELETE, &icon);
        }
        DestroyWindow(hwnd);
        delivered
    }
}
fn copy_label<const N: usize>(dst: &mut [u16; N], text: &str) {
    let mut used = 0;
    for ch in text.chars() {
        if used + ch.len_utf16() >= N {
            break;
        }
        let size = ch.len_utf16();
        ch.encode_utf16(&mut dst[used..used + size]);
        used += size;
    }
}
pub fn check_scheduler() -> Result<(), String> {
    let note = crate::model::Note {
        id: uuid::Uuid::new_v4(),
        phase: String::new(),
        text: String::new(),
        task: "Kiểm tra".into(),
        alarm: Some(chrono::Local::now().timestamp() + 86400),
    };
    schedule(&note)?;
    let key = format!("CafeMay-{}", note.id);
    let query = task_command().args(["/Query", "/TN", &key]).output();
    let cleanup = task_command()
        .args(["/Delete", "/F", "/TN", &key])
        .output()
        .map_err(|e| e.to_string())?;
    if !cleanup.status.success() {
        return Err(format!("Không dọn được lịch thử {key}"));
    }
    if query.map_err(|e| e.to_string())?.status.success() {
        Ok(())
    } else {
        Err("Không tìm thấy lịch vừa đăng ký.".into())
    }
}
pub fn desktop_sample() -> Option<serde_json::Value> {
    use windows_sys::Win32::{
        Foundation::*,
        System::{ProcessStatus::*, Threading::*},
        UI::WindowsAndMessaging::*,
    };
    let hwnd = unsafe { FindWindowW(std::ptr::null(), wide("Café Mây").as_ptr()) };
    if hwnd.is_null() {
        return None;
    }
    unsafe {
        let mut pid = 0;
        GetWindowThreadProcessId(hwnd, &mut pid);
        let handle = OpenProcess(PROCESS_QUERY_INFORMATION | PROCESS_VM_READ, 0, pid);
        if handle.is_null() {
            return None;
        }
        let cpu = || {
            let mut creation = std::mem::zeroed();
            let mut exit = std::mem::zeroed();
            let mut kernel = std::mem::zeroed();
            let mut user = std::mem::zeroed();
            if GetProcessTimes(handle, &mut creation, &mut exit, &mut kernel, &mut user) == 0 {
                return None;
            }
            let ticks = |t: FILETIME| ((t.dwHighDateTime as u64) << 32) | t.dwLowDateTime as u64;
            Some(ticks(kernel) + ticks(user))
        };
        let start = std::time::Instant::now();
        let before = cpu();
        std::thread::sleep(std::time::Duration::from_secs(3));
        let after = cpu();
        let elapsed = start.elapsed().as_secs_f64();
        let mut memory: PROCESS_MEMORY_COUNTERS = std::mem::zeroed();
        let size = std::mem::size_of_val(&memory) as u32;
        let ok = K32GetProcessMemoryInfo(handle, &mut memory, size) != 0;
        CloseHandle(handle);
        let load = before
            .zip(after)
            .map(|(a, b)| (b - a) as f64 / 100_000. / elapsed);
        Some(
            serde_json::json!({"main_window_minimized":IsIconic(hwnd)!=0,"app_working_set_mib":ok.then_some(memory.WorkingSetSize/1048576),"app_cpu_percent_of_one_core":load,"sample_seconds":elapsed}),
        )
    }
}

pub fn mouse_button_down() -> bool {
    use windows_sys::Win32::UI::Input::KeyboardAndMouse::{
        GetAsyncKeyState, VK_LBUTTON, VK_RBUTTON,
    };
    unsafe { GetAsyncKeyState(VK_LBUTTON.into()) < 0 || GetAsyncKeyState(VK_RBUTTON.into()) < 0 }
}
pub fn pointer_on_pet_menu() -> bool {
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    unsafe {
        let mut point = std::mem::zeroed();
        if GetCursorPos(&mut point) == 0 {
            return true;
        }
        let root = GetAncestor(WindowFromPoint(point), GA_ROOT);
        ["Café Mây · Chibi", "Café Mây · Tác vụ"]
            .iter()
            .any(|title| window(title) == Some(root))
    }
}
