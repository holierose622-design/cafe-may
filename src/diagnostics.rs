use crate::{
    model::{Files, Flow, Folder, Prefs, Saved},
    platform,
};
use serde_json::json;
use std::{path::Path, time::Duration};
use uuid::Uuid;

pub fn write(path: &Path) -> std::io::Result<()> {
    let start = platform::awake_ms();
    std::thread::sleep(Duration::from_millis(60));
    let clock = platform::awake_ms() > start;
    let files = Files {
        root: std::env::temp_dir().join(format!("CafeMay-check-{}", Uuid::new_v4())),
    };
    let storage = (|| -> std::io::Result<bool> {
        let mut s = Saved::default();
        s.prefs.manual = true;
        s.prefs.short = 7;
        files.save(&s)?;
        s.prefs.short = 9;
        files.save(&s)?;
        let f = Folder::new("Kiểm tra".into());
        files.archive(&f)?;
        let valid = files.load()?.prefs.short == 9
            && files.folders()?.first().is_some_and(|item| item.id == f.id);
        files.delete(&f)?;
        Ok(valid && files.folders()?.is_empty())
    })()
    .unwrap_or(false);
    let mut f = Flow::new("Kiểm tra", 1, start);
    f.pause(start + 9000);
    f.pause(start + 19000);
    let timing = f.take_chime(start + 70000)
        && !f.take_chime(start + 71000)
        && f.confirm(start + 74000, &Prefs::default())
        && f.finish(start + 80000).study == 64000;
    let scheduler = platform::check_scheduler();
    let browser = wry::webview_version();
    let running_app = platform::desktop_sample();
    let bubble = if browser.is_ok() {
        check_web_cache(files.root.join("WebView2"))
    } else {
        Err("Thiếu WebView2 Runtime.".to_owned())
    };
    // WebView2 can release its temporary profile shortly after its controllers are closed.
    for _ in 0..20 {
        if std::fs::remove_dir_all(&files.root).is_ok() || !files.root.exists() {
            break;
        }
        std::thread::sleep(Duration::from_millis(100));
    }
    let report = json!({"report_version":2,"package_version":env!("CARGO_PKG_VERSION"),"architecture":std::env::consts::ARCH,"awake_clock":clock,"session_clock":timing,"local_storage":storage,"task_registration":scheduler.is_ok(),"scheduler_error":scheduler.err(),"webview2_version":browser.ok(),"running_app":running_app,"web_cache_and_resize":bubble.is_ok(),"web_cache_error":bubble.err()});
    std::fs::write(path, serde_json::to_vec_pretty(&report)?)?;
    if clock
        && storage
        && timing
        && report["task_registration"] == true
        && report["web_cache_and_resize"] == true
    {
        Ok(())
    } else {
        Err(std::io::Error::other(
            "Một mục kiểm tra chưa đạt. Xem tệp kết quả.",
        ))
    }
}

// Check the same WebView2 controllers used by the pet, on local blank pages in an isolated profile.
fn check_web_cache(profile: std::path::PathBuf) -> Result<(), String> {
    use crate::web::Pages;
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    let title = format!("Café Mây · {}", Uuid::new_v4());
    let wide = |s: &str| s.encode_utf16().chain([0]).collect::<Vec<_>>();
    let host = unsafe {
        CreateWindowExW(
            WS_EX_NOACTIVATE | WS_EX_TOOLWINDOW,
            wide("STATIC").as_ptr(),
            wide(&title).as_ptr(),
            WS_POPUP,
            0,
            0,
            640,
            480,
            std::ptr::null_mut(),
            std::ptr::null_mut(),
            std::ptr::null_mut(),
            std::ptr::null(),
        )
    };
    if host.is_null() {
        return Err(std::io::Error::last_os_error().to_string());
    }
    let mut pages = Pages::new(profile);
    let result = (|| {
        const A: &str = "about:blank#first";
        const B: &str = "about:blank#second";
        let small = [8, 40, 320, 240];
        let large = [8, 40, 550, 384];
        pages.show(&title, A, small);
        check_script(
            &pages,
            "location.hash === '#first' && (window.cafeMayTest=73) === 73",
        )?;
        pages.show(&title, B, small);
        check_script(
            &pages,
            "location.hash === '#second' && (window.cafeMayTest=91) === 91",
        )?;
        pages.show(&title, A, large);
        check_script(&pages, "window.cafeMayTest === 73")?;
        let size = pages
            .active_page()
            .ok_or("Bong bóng chưa mở.")?
            .bounds()
            .map_err(|e| e.to_string())?
            .size
            .to_physical::<u32>(1.);
        if size.width != 550 || size.height != 384 {
            return Err(format!(
                "Kích thước WebView2 thực tế: {} × {}",
                size.width, size.height
            ));
        }
        pages.set_hidden(true);
        pages.show(&title, A, small);
        if pages.active_page().is_some() {
            return Err("Trang vẫn hoạt động trên khung đã thu gọn.".into());
        }
        pages.set_hidden(false);
        pages.show(&title, A, small);
        check_script(&pages, "window.cafeMayTest === 73")?;
        pages.remove(A);
        pages.show(&title, B, small);
        check_script(&pages, "window.cafeMayTest === 91")?;
        pages.close();
        if pages.contains(A) || pages.contains(B) {
            return Err("Trang vẫn còn trong bộ nhớ đệm sau khi đóng.".into());
        }
        Ok(())
    })();
    drop(pages);
    unsafe {
        DestroyWindow(host);
    }
    result
}
fn check_script(pages: &crate::web::Pages, expression: &str) -> Result<(), String> {
    use std::{sync::mpsc, time::Instant};
    use windows_sys::Win32::UI::WindowsAndMessaging::*;
    let page = pages.active_page().ok_or_else(|| {
        pages
            .error
            .clone()
            .unwrap_or_else(|| "Chưa tạo được trang kiểm tra.".into())
    })?;
    let deadline = Instant::now() + Duration::from_secs(5);
    while Instant::now() < deadline {
        let (tx, rx) = mpsc::channel();
        page.evaluate_script_with_callback(expression, move |json| {
            let _ = tx.send(json);
        })
        .map_err(|err| err.to_string())?;
        while Instant::now() < deadline {
            // WebView2 delivers navigation and script replies on its creating thread.
            unsafe {
                let mut msg = std::mem::zeroed();
                while PeekMessageW(&mut msg, std::ptr::null_mut(), 0, 0, PM_REMOVE) != 0 {
                    TranslateMessage(&msg);
                    DispatchMessageW(&msg);
                }
            }
            if let Ok(value) = rx.try_recv() {
                if value == "true" {
                    return Ok(());
                }
                break;
            }
            std::thread::sleep(Duration::from_millis(10));
        }
        std::thread::sleep(Duration::from_millis(10));
    }
    Err(format!(
        "WebView2 chưa xác nhận điều kiện thử: {expression}"
    ))
}
