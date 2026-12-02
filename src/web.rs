// The egui window owns this child HWND. Drop every controller before closing its host.
use crate::platform;
use raw_window_handle::{
    HandleError, HasWindowHandle, RawWindowHandle, Win32WindowHandle, WindowHandle,
};
use std::{
    cell::OnceCell,
    collections::HashMap,
    num::NonZeroIsize,
    rc::{Rc, Weak},
};
use wry::{WebContext, WebView, WebViewBuilder, WebViewBuilderExtWindows};

pub const TITLE: &str = "Café Mây · Bong bóng web";
struct Host(NonZeroIsize);
impl HasWindowHandle for Host {
    fn window_handle(&self) -> Result<WindowHandle<'_>, HandleError> {
        Ok(unsafe {
            WindowHandle::borrow_raw(RawWindowHandle::Win32(Win32WindowHandle::new(self.0)))
        })
    }
}
pub struct Pages {
    views: HashMap<String, Rc<WebView>>,
    profile: WebContext,
    current: Option<String>,
    bounds: Option<[i32; 4]>,
    hidden: bool,
    pub error: Option<String>,
}
impl Pages {
    pub fn new(dir: std::path::PathBuf) -> Self {
        Self {
            views: HashMap::new(),
            profile: WebContext::new(Some(dir)),
            current: None,
            bounds: None,
            hidden: false,
            error: None,
        }
    }
    pub fn is_hidden(&self) -> bool {
        self.hidden
    }
    pub fn set_hidden(&mut self, hidden: bool) {
        if self.hidden == hidden {
            return;
        }
        self.hidden = hidden;
        if hidden {
            if let Some(page) = self.current.take().and_then(|url| self.views.get(&url)) {
                let _ = page.set_visible(false);
            }
            self.bounds = None;
        }
    }
    pub fn contains(&self, url: &str) -> bool {
        self.views.contains_key(url)
    }
    pub fn active_page(&self) -> Option<&WebView> {
        self.current
            .as_ref()
            .and_then(|url| self.views.get(url))
            .map(Rc::as_ref)
    }
    pub fn reload(&mut self) {
        if let Some(page) = self.active_page() {
            if let Err(err) = page.reload() {
                self.error = Some(err.to_string());
            }
        }
    }
    pub fn remove(&mut self, url: &str) {
        self.views.remove(url);
        if self.current.as_deref() == Some(url) {
            self.current = None;
            self.error = None;
        }
    }
    pub fn close(&mut self) {
        self.views.clear();
        self.current = None;
        self.error = None;
        self.bounds = None;
        self.hidden = false;
    }
    pub fn show(&mut self, host_title: &str, url: &str, bounds: [i32; 4]) {
        if self.hidden || (self.current.as_deref() == Some(url) && self.bounds == Some(bounds)) {
            return;
        }
        if self.error.is_some() && self.current.as_deref() == Some(url) {
            return;
        }
        let rect = wry::Rect {
            position: wry::dpi::PhysicalPosition::new(bounds[0], bounds[1]).into(),
            size: wry::dpi::PhysicalSize::new(bounds[2].max(1) as u32, bounds[3].max(1) as u32)
                .into(),
        };
        if self.current.as_deref() != Some(url) {
            self.error = None;
            if let Some(old) = self.current.take().and_then(|k| self.views.get(&k)) {
                let _ = old.set_visible(false);
            }
            let Some(hwnd) = platform::window(host_title) else {
                return;
            };
            if !self.views.contains_key(url) {
                let host = Host(NonZeroIsize::new(hwnd as isize).unwrap());
                let slot = Rc::new(OnceCell::<Weak<WebView>>::new());
                let popup = slot.clone();
                let web = WebViewBuilder::with_web_context(&mut self.profile)
                    .with_additional_browser_args("")
                    .with_focused(false)
                    .with_url(url)
                    .with_bounds(rect)
                    .with_navigation_handler(|target| {
                        url::Url::parse(&target).is_ok_and(|address| {
                            matches!(address.scheme(), "http" | "https" | "about")
                        })
                    })
                    .with_new_window_req_handler(move |target| {
                        if url::Url::parse(&target)
                            .is_ok_and(|u| matches!(u.scheme(), "http" | "https"))
                        {
                            if let Some(page) = popup.get().and_then(Weak::upgrade) {
                                let _ = page.load_url(&target);
                            }
                        }
                        false
                    })
                    .build_as_child(&host);
                match web {
                    Ok(view) => {
                        let view = Rc::new(view);
                        let _ = slot.set(Rc::downgrade(&view));
                        self.views.insert(url.into(), view);
                    }
                    Err(e) => {
                        self.current = Some(url.to_owned());
                        self.error = Some(format!("Không mở được WebView2: {e}"));
                        return;
                    }
                }
            }
            self.current = Some(url.to_owned());
            if let Some(page) = self.views.get(url) {
                let _ = page.set_visible(true);
                if unsafe { windows_sys::Win32::UI::WindowsAndMessaging::IsWindowVisible(hwnd) }
                    != 0
                {
                    let _ = page.focus();
                }
            }
            self.bounds = None;
        }
        if self.bounds != Some(bounds) {
            if let Some(page) = self.views.get(url) {
                let _ = page.set_bounds(rect);
            }
            self.bounds = Some(bounds);
        }
    }
}
