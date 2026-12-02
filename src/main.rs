#![cfg_attr(windows, windows_subsystem = "windows")]
#[cfg(windows)]
mod art;
#[path = "../../Clock/session.rs"]
mod clock;
#[cfg(windows)]
mod diagnostics;
mod model;
#[cfg(windows)]
mod platform;
#[cfg(windows)]
mod ui;
#[cfg(windows)]
mod web;
#[cfg(windows)]
fn run() -> Result<(), Box<dyn std::error::Error>> {
    use eframe::egui;
    if std::env::args().nth(1).as_deref() == Some("--remind") {
        if let Some(id) = std::env::args()
            .nth(2)
            .and_then(|v| uuid::Uuid::parse_str(&v).ok())
        {
            platform::remind(id)
        }
        return Ok(());
    }
    if std::env::args_os().nth(1).as_deref() == Some(std::ffi::OsStr::new("--diagnostics")) {
        let path = std::env::args_os()
            .nth(2)
            .ok_or("Thiếu đường dẫn tệp kết quả.")?;
        diagnostics::write(std::path::Path::new(&path))?;
        return Ok(());
    }
    let Some(_instance) = platform::Instance::start()? else {
        return Ok(());
    };
    let options = eframe::NativeOptions {
        viewport: egui::ViewportBuilder::default()
            .with_title("Café Mây")
            .with_inner_size([835., 456.])
            .with_min_inner_size([710., 439.])
            .with_transparent(true)
            .with_icon(egui::IconData::from({
                let img = image::load_from_memory(include_bytes!("../../Assets/Rig/brand-cup.png"))
                    .unwrap()
                    .to_rgba8();
                egui::IconData {
                    width: img.width(),
                    height: img.height(),
                    rgba: img.into_raw(),
                }
            })),
        renderer: eframe::Renderer::Glow,
        ..Default::default()
    };
    eframe::run_native(
        "Café Mây",
        options,
        Box::new(|cc| Ok(Box::new(ui::Cafe::new(cc)?))),
    )?;
    Ok(())
}
#[cfg(windows)]
fn main() {
    if let Err(err) = run() {
        platform::startup_error(&format!("Không mở được Café Mây.\n{err}"));
        std::process::exit(1);
    }
}
#[cfg(not(windows))]
fn main() {
    eprintln!("Build for Windows 11 x64 to run Café Mây.");
}
