use crate::{art::Art, clock::*, model::*, platform};
use chrono::{Duration as DateDuration, Local, TimeZone};
use eframe::egui::*;
use std::time::{Duration, Instant};
use uuid::Uuid;

const CREAM: Color32 = Color32::from_rgb(254, 248, 237);
const INK: Color32 = Color32::from_rgb(38, 54, 66);
const SEA: Color32 = Color32::from_rgb(26, 77, 107);
const BISCUIT: Color32 = Color32::from_rgb(224, 209, 179);
const RED: Color32 = Color32::from_rgb(173, 41, 46);
fn heading(ui: &mut Ui, text: &str) {
    ui.label(RichText::new(text).size(30.).color(INK));
}
fn primary(ui: &mut Ui, text: &str) -> bool {
    ui.add_sized(
        [ui.available_width(), 46.],
        Button::new(RichText::new(text).color(Color32::WHITE))
            .fill(SEA)
            .corner_radius(12),
    )
    .clicked()
}
fn danger(ui: &mut Ui) -> bool {
    ui.add(
        Button::new(RichText::new("Huỷ phiên").color(Color32::WHITE))
            .fill(RED)
            .corner_radius(9),
    )
    .clicked()
}
fn card() -> Frame {
    Frame::new()
        .fill(CREAM)
        .corner_radius(14)
        .stroke(Stroke::new(1_f32, BISCUIT))
        .inner_margin(9)
}
fn metric(ui: &mut Ui, key: &str, value: String) {
    ui.horizontal(|ui| {
        ui.label(key);
        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
            ui.label(value);
        });
    });
}
#[derive(Default)]
struct Editor {
    open: bool,
    folder: Option<Uuid>,
    filter: Option<String>,
    text: String,
    task: String,
    alarm: bool,
    day: String,
    time: String,
    edit_day: bool,
    ask_folder: bool,
    folder_name: String,
    delete: Option<(Option<Uuid>, Option<Uuid>)>,
    error: String,
}
impl Editor {
    fn reset_alarm(&mut self) {
        let next = Local::now() + DateDuration::minutes(5);
        self.day = next.format("%d/%m/%Y").to_string();
        self.time = next.format("%H:%M").to_string();
        self.edit_day = false;
        self.alarm = false;
    }
}
#[derive(Clone, Copy, PartialEq)]
enum SiteEntryFrom {
    Settings,
    Pet,
    Bubble,
}
pub struct Cafe {
    shade: platform::Shade,
    click_due: Option<Instant>,
    choose_page: bool,
    choose_size: bool,
    web_origin: Option<Pos2>,
    last_layout: Option<(Pos2, Vec2, Instant)>,
    art: Art,
    files: Files,
    saved: Saved,
    flow: Option<Flow>,
    name: String,
    minutes: String,
    folders: Vec<Folder>,
    settings: bool,
    tab: usize,
    editor: Editor,
    error: String,
    finishing: bool,
    quit_after: bool,
    resume_if_cancelled: bool,
    review: Option<String>,
    jump: Option<Instant>,
    started: Instant,
    reduced: bool,
    next_chat: u64,
    chat: Option<(String, u64)>,
    line_index: usize,
    menu: bool,
    menu_pointer_down: bool,
    site_form: Option<SiteEntryFrom>,
    site_name: String,
    site_url: String,
    web: crate::web::Pages,
    bubble: Option<String>,
    pet_pos: Option<Pos2>,
    pet_dragged: bool,
}
impl Cafe {
    pub fn new(cc: &eframe::CreationContext<'_>) -> std::io::Result<Self> {
        let ctx = &cc.egui_ctx;
        let mut fonts = FontDefinitions::default();
        fonts.font_data.insert(
            "Itim".into(),
            FontData::from_static(include_bytes!("../../Assets/Fonts/Itim-Regular.ttf")).into(),
        );
        fonts
            .families
            .get_mut(&FontFamily::Proportional)
            .unwrap()
            .insert(0, "Itim".into());
        ctx.set_fonts(fonts);
        ctx.set_visuals(Visuals::light());
        ctx.style_mut(|s| {
            s.visuals.panel_fill = CREAM;
            s.visuals.window_fill = CREAM;
            s.visuals.override_text_color = Some(INK);
            s.text_styles
                .insert(TextStyle::Body, FontId::proportional(16.));
            s.text_styles
                .insert(TextStyle::Button, FontId::proportional(16.));
        });
        let files = Files {
            root: platform::data_dir()?,
        };
        let saved = files.load()?;
        let folders = files.folders()?;
        let next_chat = platform::awake_ms() + saved.prefs.interval as u64 * 60_000;
        let web = crate::web::Pages::new(files.root.join("WebView2"));
        Ok(Self {
            shade: Default::default(),
            click_due: None,
            choose_page: false,
            choose_size: false,
            web_origin: None,
            last_layout: None,
            web,
            art: Art::load(ctx),
            minutes: saved.prefs.minutes.to_string(),
            pet_pos: saved.prefs.pet_origin.map(Pos2::from),
            files,
            saved,
            folders,
            flow: None,
            name: String::new(),
            settings: false,
            tab: 0,
            editor: Editor::default(),
            error: String::new(),
            finishing: false,
            quit_after: false,
            resume_if_cancelled: false,
            review: None,
            jump: None,
            started: Instant::now(),
            reduced: platform::reduced_motion(),
            next_chat,
            chat: None,
            line_index: 0,
            menu: false,
            menu_pointer_down: false,
            site_form: None,
            site_name: String::new(),
            site_url: String::new(),
            bubble: None,
            pet_dragged: false,
        })
    }
    fn save(&mut self) {
        if let Err(e) = self.files.save(&self.saved) {
            self.error = format!("Không lưu được dữ liệu: {e}");
        }
    }
    fn open_notes(&mut self, filter: Option<String>) {
        if self.saved.prefs.notes {
            if !self.editor.open {
                self.editor.reset_alarm();
            }
            self.editor.open = true;
            self.editor.folder = None;
            self.editor.filter = filter;
            self.review = None;
            self.chat = None;
        }
    }
    fn start(&mut self, now: u64) {
        if let Ok(minutes @ 1..=120) = self.minutes.parse::<u32>() {
            self.saved.prefs.minutes = minutes;
            self.flow = Some(Flow::new(&self.name, minutes, now));
            self.saved.recap = None;
            self.review = None;
            self.chat = None;
            self.line_index = 0;
            self.next_chat = now + self.saved.prefs.interval as u64 * 60_000;
            self.save()
        }
    }
    fn confirm(&mut self, now: u64) {
        if let Some(f) = &mut self.flow {
            let old = phase(f.read(now));
            if f.confirm(now, &self.saved.prefs) {
                self.jump = None;
                self.chat = None;
                self.review = (self.saved.prefs.notes
                    && f.folder.notes.iter().any(|n| n.phase == old))
                .then_some(old);
            }
        }
    }
    fn request_finish(&mut self, now: u64, quit: bool) {
        self.quit_after = quit;
        if let Some(f) = &mut self.flow {
            self.resume_if_cancelled = f.paused_at.is_none();
            if self.resume_if_cancelled {
                f.pause(now)
            }
            if !f.folder.notes.is_empty() {
                self.finishing = true
            } else {
                self.finish(now, false)
            }
        }
    }
    fn finish(&mut self, now: u64, archive: bool) {
        if let Some(f) = &mut self.flow {
            if archive {
                if let Err(e) = self.files.archive(&f.folder) {
                    self.error = e.to_string();
                    return;
                }
                self.folders.insert(0, f.folder.clone());
            }
            self.saved.recap = Some(f.finish(now));
        }
        self.next_chat = now + self.saved.prefs.interval as u64 * 60_000;
        self.flow = None;
        self.finishing = false;
        self.chat = None;
        self.review = None;
        self.editor.open = false;
        self.save()
    }
    fn due_note(&self) -> Option<Note> {
        if !self.saved.prefs.notes {
            return None;
        }
        let wall = Local::now().timestamp();
        self.saved
            .alarms
            .iter()
            .filter(|n| n.alarm.is_some_and(|a| a <= wall))
            .min_by_key(|n| n.alarm)
            .cloned()
    }
    fn ack(&mut self, id: Uuid) {
        let mut updated = self.saved.clone();
        updated.alarms.retain(|n| n.id != id);
        match self.files.save(&updated) {
            Ok(()) => {
                self.saved = updated;
                platform::cancel(id);
            }
            Err(err) => self.error = err.to_string(),
        }
    }
    fn tick(&mut self, now: u64) {
        let mut due = false;
        let mut paused = false;
        if let Some(f) = &mut self.flow {
            let s = f.read(now);
            due = s.due != 0;
            paused = f.paused_at.is_some();
            if f.take_chime(now) {
                self.jump = Some(Instant::now());
                let key = phase(s);
                if self.saved.prefs.notes && f.folder.notes.iter().any(|n| n.phase == key) {
                    self.review = Some(key)
                }
                if self.saved.prefs.chimes {
                    platform::chime(s.is_rest != 0)
                }
            }
        }
        let p = &self.saved.prefs;
        if !p.chat
            || p.display == DisplayMode::Hidden
            || due
            || paused
            || (self.flow.is_none() && p.display != DisplayMode::Assistant)
        {
            self.chat = None;
            return;
        }
        if self.chat.as_ref().is_some_and(|c| now >= c.1) {
            self.chat = None
        }
        if now >= self.next_chat {
            self.next_chat = now + p.interval.clamp(1, 120) as u64 * 60_000;
            let lines: Vec<_> = p.lines.iter().filter(|s| !s.trim().is_empty()).collect();
            if !lines.is_empty() {
                let i = if p.random {
                    Uuid::new_v4().as_u128() as usize
                } else {
                    self.line_index
                };
                self.line_index = self.line_index.wrapping_add(1);
                self.chat = Some((lines[i % lines.len()].to_string(), now + 10_000));
            }
        }
    }
    fn desk(&mut self, ctx: &Context, now: u64) {
        SidePanel::right("session")
            .exact_width(335.)
            .resizable(false)
            .frame(Frame::new().fill(CREAM).inner_margin(24))
            .show(ctx, |ui| {
                ui.allocate_ui_with_layout(
                    vec2(ui.available_width(), 24.),
                    Layout::right_to_left(Align::Center),
                    |ui| {
                        if self.saved.prefs.notes && tool_button(ui, Tool::Notes).clicked() {
                            self.open_notes(None)
                        }
                    },
                );
                ScrollArea::vertical().show(ui, |ui| {
                    if !self.error.is_empty() {
                        ui.colored_label(RED, &self.error);
                    }
                    if let Some(f) = &self.flow {
                        let s = f.read(now);
                        let paused = f.paused_at.is_some();
                        heading(ui, &f.folder.name);
                        ui.label(phase(s));
                        ui.label(RichText::new(clock(s)).size(50.));
                        ui.add(
                            ProgressBar::new((s.elapsed as f32 / s.target as f32).min(1.))
                                .fill(SEA),
                        );
                        if paused {
                            if primary(ui, "Quay trở lại pha") {
                                self.flow.as_mut().unwrap().pause(now)
                            }
                            if danger(ui) {
                                self.request_finish(now, false)
                            }
                        } else if s.due != 0 {
                            ui.label(if s.is_rest != 0 {
                                "Học bài thôi"
                            } else {
                                "Nghỉ ngơi thôi"
                            });
                            if primary(
                                ui,
                                if s.is_rest != 0 {
                                    "Bắt đầu học"
                                } else {
                                    "Bắt đầu nghỉ"
                                },
                            ) {
                                self.confirm(now)
                            }
                        } else {
                            ui.label(if self.saved.prefs.display == DisplayMode::Hidden {
                                "Xác nhận chuyển pha tại cửa sổ này."
                            } else {
                                "Chibi sẽ nhắc khi đến giờ."
                            });
                        }
                        ui.separator();
                        metric(ui, "Tổng thời gian học", duration(s.study));
                        metric(ui, "Tổng thời gian nghỉ", duration(s.rest));
                        if !paused && ui.button("Tạm dừng pha").clicked() {
                            self.flow.as_mut().unwrap().pause(now);
                            self.chat = None;
                        }
                        if self.saved.prefs.display == DisplayMode::Hidden {
                            self.review_buttons(ui)
                        }
                    } else if let Some(r) = &self.saved.recap {
                        heading(ui, "Tổng kết phiên");
                        ui.label(&r.name);
                        metric(ui, "Đã học", duration(r.study));
                        metric(ui, "Đã nghỉ", duration(r.rest));
                        metric(ui, "Tổng thời gian", duration(r.study + r.rest));
                        metric(ui, "Flow đã sang nghỉ", r.completed.to_string());
                        if primary(ui, "Tạo phiên mới") {
                            self.saved.recap = None;
                            self.save()
                        }
                    } else {
                        heading(ui, "Phiên học mới");
                        ui.add_space(9.);
                        ui.label("Tên phiên");
                        ui.add(TextEdit::singleline(&mut self.name).hint_text("Bạn muốn học gì?"));
                        ui.add_space(8.);
                        ui.label("Thời gian mỗi flow");
                        ui.horizontal(|ui| {
                            if ui.button("−").clicked() {
                                self.minutes = self
                                    .saved
                                    .prefs
                                    .minutes
                                    .saturating_sub(1)
                                    .max(1)
                                    .to_string()
                            }
                            ui.add(TextEdit::singleline(&mut self.minutes).desired_width(50.));
                            ui.label("phút");
                            if ui.button("+").clicked() {
                                self.minutes = (self.saved.prefs.minutes + 1).min(120).to_string()
                            }
                        });
                        let valid = self
                            .minutes
                            .parse::<u32>()
                            .ok()
                            .filter(|n| (1..=120).contains(n));
                        if let Some(n) = valid {
                            if self.saved.prefs.minutes != n {
                                self.saved.prefs.minutes = n;
                                self.save()
                            }
                        } else {
                            ui.colored_label(RED, "Nhập từ 1 đến 120 phút.");
                        }
                        let (s, l) = self.saved.prefs.breaks();
                        let mins = self.saved.prefs.minutes as u64 * 60_000;
                        card().show(ui, |ui| {
                            ui.label("Nhịp học dự kiến");
                            flow_bars(ui);
                            ui.label(format!(
                                "Nghỉ {} phút sau mỗi flow, {} phút sau flow thứ tư.",
                                cafe_planned_break(mins, 1, s, l) / 60_000,
                                cafe_planned_break(mins, 4, s, l) / 60_000
                            ));
                        });
                        ui.add_space(8.);
                        ui.add_enabled_ui(valid.is_some(), |ui| {
                            if primary(ui, "Bắt đầu phiên học") {
                                self.start(now)
                            }
                        });
                    }
                });
            });
        CentralPanel::default().frame(Frame::NONE).show(ctx, |ui| {
            let r = ui.max_rect();
            self.art
                .paint(ui.painter(), r, true, self.time(), false, None);
            scene_shade(ui.painter(), r);
            self.art.cup(
                ui.painter(),
                Rect::from_min_size(r.min + vec2(25., 25.), vec2(36., 30.)),
            );
            ui.painter().text(
                r.min + vec2(68., 25.),
                Align2::LEFT_TOP,
                "Café Mây",
                FontId::proportional(29.),
                Color32::WHITE,
            );
            ui.scope_builder(
                UiBuilder::new().max_rect(Rect::from_min_size(
                    pos2(r.left() + 18., r.bottom() - 51.),
                    vec2(r.width() - 32., 42.),
                )),
                |ui| {
                    ui.horizontal(|ui| {
                        ui.colored_label(Color32::WHITE, "Pomodoro");
                        ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                            if tool_button(ui, Tool::Sound(self.saved.prefs.chimes)).clicked() {
                                self.saved.prefs.chimes ^= true;
                                self.save();
                            }
                            if tool_button(ui, Tool::Settings).clicked() {
                                self.settings = true
                            }
                            if self.flow.is_some() && danger(ui) {
                                self.request_finish(now, false)
                            }
                        });
                    });
                },
            );
        });
    }
    fn time(&self) -> f32 {
        if self.reduced {
            0.
        } else {
            self.started.elapsed().as_secs_f32()
        }
    }
    fn review_buttons(&mut self, ui: &mut Ui) {
        if let Some(key) = self.review.clone() {
            ui.label("Xem ghi chú của pha này?");
            ui.horizontal(|ui| {
                if ui.button("Xem").clicked() {
                    self.open_notes(Some(key))
                }
                if ui.button("Để sau").clicked() {
                    self.review = None
                }
            });
        }
    }
    fn settings(&mut self, ctx: &Context, now: u64) {
        if !self.settings {
            return;
        }
        let mut open = true;
        Window::new("Cài đặt")
            .open(&mut open)
            .collapsible(false)
            .default_width(425.)
            .vscroll(true)
            .show(ctx, |ui| {
                ui.horizontal(|ui| {
                    for (i, name) in ["Phiên học", "Chibi", "Trang web", "Ghi chú"]
                        .iter()
                        .enumerate()
                    {
                        ui.selectable_value(&mut self.tab, i, *name);
                    }
                });
                ui.separator();
                let before = self.saved.prefs.clone();
                let p = &mut self.saved.prefs;
                match self.tab {
                    0 => {
                        ui.heading("Thời gian nghỉ");
                        ui.horizontal(|ui| {
                            ui.selectable_value(&mut p.manual, false, "Tự động (mặc định)");
                            ui.selectable_value(&mut p.manual, true, "Tự đặt");
                        });
                        if p.manual {
                            for (label, value) in
                                [("Nghỉ ngắn", &mut p.short), ("Nghỉ dài", &mut p.long)]
                            {
                                ui.horizontal(|ui| {
                                    ui.label(label);
                                    ui.add(DragValue::new(value).range(1..=120).suffix(" phút"));
                                });
                            }
                        } else {
                            ui.label("Tính theo thời gian thực học. Nghỉ dài sau mỗi 4 flow.");
                        }
                        ui.separator();
                        ui.checkbox(&mut p.chimes, "Phát chuông khi đến giờ học hoặc nghỉ");
                    }
                    1 => {
                        ui.heading("Hiển thị trên desktop");
                        ui.horizontal(|ui| {
                            for (mode, label) in [
                                (DisplayMode::Hidden, "Ẩn"),
                                (DisplayMode::Session, "Theo phiên"),
                                (DisplayMode::Assistant, "Trợ lý"),
                            ] {
                                ui.selectable_value(&mut p.display, mode, label);
                            }
                        });
                        if p.display == DisplayMode::Assistant {
                            let mut actions = Vec::new();
                            if p.notes {
                                actions.push(("Ghi chú".to_owned(), "notes".to_owned()))
                            }
                            actions.extend(
                                SERVICES.iter().map(|(n, u)| (n.to_string(), u.to_string())),
                            );
                            actions.extend(p.sites.iter().map(|s| (s.name.clone(), s.url.clone())));
                            let selected = actions
                                .iter()
                                .find(|(_, u)| u == &p.double_click)
                                .map_or("ChatGPT", |(n, _)| n);
                            ComboBox::from_label("Nhấp đúp để mở")
                                .selected_text(selected)
                                .show_ui(ui, |ui| {
                                    for (name, key) in actions {
                                        ui.selectable_value(&mut p.double_click, key, name);
                                    }
                                });
                        }
                        if p.display != DisplayMode::Hidden {
                            ui.separator();
                            ui.checkbox(&mut p.chat, "Lời nhắn định kỳ");
                            if p.chat {
                                ui.indent("thoai", |ui| {
                                    ui.horizontal(|ui| {
                                        ui.label("Nhắc mỗi");
                                        ui.add(
                                            DragValue::new(&mut p.interval)
                                                .range(1..=120)
                                                .suffix(" phút"),
                                        );
                                    });
                                    let mut remove = None;
                                    let several = p.lines.len() > 1;
                                    for (i, line) in p.lines.iter_mut().enumerate() {
                                        ui.horizontal(|ui| {
                                            ui.text_edit_singleline(line);
                                            if several && ui.button("−").clicked() {
                                                remove = Some(i)
                                            }
                                        });
                                    }
                                    if let Some(i) = remove {
                                        p.lines.remove(i);
                                    }
                                    if ui.button("+ Thêm câu thoại").clicked() {
                                        p.lines.push(String::new())
                                    }
                                    if several {
                                        ui.horizontal(|ui| {
                                            ui.selectable_value(&mut p.random, false, "Luân phiên");
                                            ui.selectable_value(&mut p.random, true, "Ngẫu nhiên");
                                        });
                                    }
                                    ui.checkbox(&mut p.spotlight, "Làm tối màn hình khi chibi nói");
                                });
                            }
                        }
                    }
                    2 => {
                        if ui.button("+ Thêm web").clicked() {
                            self.site_form = Some(SiteEntryFrom::Settings);
                        }
                        let mut remove = None;
                        for site in &p.sites {
                            ui.horizontal(|ui| {
                                ui.vertical(|ui| {
                                    ui.label(&site.name);
                                    ui.small(&site.url);
                                });
                                if ui.button("Xoá").clicked() {
                                    remove = Some(site.url.clone())
                                }
                            });
                        }
                        if let Some(url) = remove {
                            p.remove_site(&url);
                            self.web.remove(&url);
                            if self.bubble.as_ref() == Some(&url) {
                                self.web.set_hidden(true);
                                self.bubble = SERVICES
                                    .iter()
                                    .map(|(_, u)| *u)
                                    .chain(p.sites.iter().map(|s| s.url.as_str()))
                                    .find(|u| self.web.contains(u))
                                    .map(str::to_owned);
                                self.web_origin = None;
                                if self.bubble.is_none() {
                                    self.web.close();
                                }
                            }
                        }
                    }
                    _ => {
                        ui.checkbox(&mut p.notes, "Ghi chú và nhắc việc");
                    }
                }
                if !p.notes && p.double_click == "notes" {
                    p.double_click = SERVICES[0].1.into()
                }
                if p != &before {
                    if p.interval != before.interval
                        || p.chat != before.chat
                        || p.display != before.display
                    {
                        self.next_chat = now + p.interval as u64 * 60_000;
                    }
                    if !p.notes {
                        self.editor.open = false
                    }
                    self.save();
                }
                if !self.error.is_empty() {
                    ui.colored_label(RED, &self.error);
                }
            });
        self.settings = open;
    }
    fn add_note(&mut self) -> Result<(), String> {
        let e = &mut self.editor;
        let alarm = if e.alarm {
            if e.task.trim().is_empty() {
                return Err("Nhập tên việc cần nhắc.".into());
            }
            Some(alarm_time(&e.day, &e.time)?)
        } else {
            None
        };
        if e.text.trim().is_empty() && alarm.is_none() {
            return Err("Nhập ghi chú hoặc đặt nhắc việc.".into());
        }
        let phase = self
            .flow
            .as_ref()
            .map(|f| phase(f.read(platform::awake_ms())))
            .unwrap_or_else(|| "Ngoài phiên".into());
        let note = Note {
            id: Uuid::new_v4(),
            phase,
            text: e.text.trim().into(),
            task: if alarm.is_some() {
                e.task.trim().into()
            } else {
                String::new()
            },
            alarm,
        };
        if self.flow.is_none() && e.folder_name.trim().is_empty() {
            e.ask_folder = true;
            return Ok(());
        }
        let mut saved = self.saved.clone();
        if alarm.is_some() {
            saved.alarms.push(note.clone());
            self.files.save(&saved).map_err(|e| e.to_string())?;
        }
        if let Some(f) = &mut self.flow {
            f.folder.notes.push(note.clone())
        } else {
            let name = e.folder_name.trim();
            let index = self.folders.iter().position(|f| f.name == name);
            let mut folder = index
                .map(|i| self.folders[i].clone())
                .unwrap_or_else(|| Folder::new(name.to_string()));
            folder.notes.push(note.clone());
            if let Err(err) = self.files.archive(&folder) {
                if alarm.is_some() {
                    self.files.save(&self.saved).map_err(|e| e.to_string())?;
                }
                return Err(err.to_string());
            }
            e.folder = Some(folder.id);
            if let Some(i) = index {
                self.folders[i] = folder
            } else {
                self.folders.insert(0, folder);
            }
        }
        self.saved = saved;
        e.text.clear();
        e.task.clear();
        e.folder_name.clear();
        e.ask_folder = false;
        e.error.clear();
        e.reset_alarm();
        if alarm.is_some() {
            platform::schedule(&note)?;
        }
        Ok(())
    }
    fn delete_notes(&mut self, folder: Option<Uuid>, note: Option<Uuid>) -> Result<(), String> {
        let removed = if let Some(fid) = folder {
            let i = self
                .folders
                .iter()
                .position(|f| f.id == fid)
                .ok_or("Không tìm thấy thư mục.")?;
            if let Some(nid) = note {
                let mut f = self.folders[i].clone();
                f.notes.retain(|n| n.id != nid);
                self.files.archive(&f).map_err(|e| e.to_string())?;
                self.folders[i] = f;
                vec![nid]
            } else {
                self.files
                    .delete(&self.folders[i])
                    .map_err(|e| e.to_string())?;
                self.editor.folder = None;
                self.folders
                    .remove(i)
                    .notes
                    .into_iter()
                    .map(|n| n.id)
                    .collect()
            }
        } else if let (Some(f), Some(nid)) = (&mut self.flow, note) {
            f.folder.notes.retain(|n| n.id != nid);
            vec![nid]
        } else {
            vec![]
        };
        let mut updated = self.saved.clone();
        let mut cancelled = Vec::new();
        updated.alarms.retain(|n| {
            if removed.contains(&n.id) {
                cancelled.push(n.id);
                false
            } else {
                true
            }
        });
        self.files.save(&updated).map_err(|err| err.to_string())?;
        self.saved = updated;
        for id in cancelled {
            platform::cancel(id);
        }
        Ok(())
    }
    fn notebook(&mut self, ui: &mut Ui) {
        ui.heading("Ghi chú");
        ScrollArea::vertical().show(ui, |ui| {
            ui.add(
                TextEdit::multiline(&mut self.editor.text)
                    .hint_text("Ghi lại điều bạn muốn nhớ…")
                    .desired_width(f32::INFINITY)
                    .desired_rows(3),
            );
            if ui
                .selectable_label(self.editor.alarm, "◷  Nhắc việc")
                .clicked()
            {
                self.editor.alarm ^= true
            }
            if self.editor.alarm {
                ui.add(TextEdit::singleline(&mut self.editor.task).hint_text("Tên việc cần làm"));
                ui.horizontal(|ui| {
                    ui.label("Giờ");
                    ui.add(TextEdit::singleline(&mut self.editor.time).desired_width(52.));
                    if self.editor.edit_day {
                        ui.add(TextEdit::singleline(&mut self.editor.day).desired_width(100.));
                    } else if ui.button(&self.editor.day).clicked() {
                        self.editor.edit_day = true
                    }
                });
            }
            if self.editor.ask_folder {
                ui.label("Tên thư mục lưu ghi chú");
                ui.text_edit_singleline(&mut self.editor.folder_name);
            }
            if ui.button("Lưu ghi chú").clicked() {
                if let Err(e) = self.add_note() {
                    self.editor.error = e
                }
            }
            if !self.editor.error.is_empty() {
                ui.colored_label(RED, &self.editor.error);
            }
            ui.separator();
            if self.flow.is_some()
                && ui
                    .selectable_label(self.editor.folder.is_none(), "Phiên hiện tại")
                    .clicked()
            {
                self.editor.folder = None;
                self.editor.filter = None;
            }
            for folder in &self.folders {
                ui.horizontal(|ui| {
                    if ui
                        .selectable_label(self.editor.folder == Some(folder.id), &folder.name)
                        .clicked()
                    {
                        self.editor.folder = Some(folder.id);
                        self.editor.filter = None;
                    }
                    if ui.small_button("Xoá thư mục").clicked() {
                        self.editor.delete = Some((Some(folder.id), None));
                    }
                });
            }
            if let Some(key) = &self.editor.filter {
                ui.label(key);
                if ui.button("Xem tất cả các pha").clicked() {
                    self.editor.filter = None
                }
            }
            let selected = self
                .editor
                .folder
                .and_then(|id| self.folders.iter().find(|f| f.id == id))
                .or_else(|| self.flow.as_ref().map(|f| &f.folder));
            if let Some(f) = selected {
                for n in f.notes.iter().rev().filter(|n| {
                    self.editor
                        .filter
                        .as_ref()
                        .is_none_or(|key| key == &n.phase)
                }) {
                    ui.separator();
                    ui.label(&n.text);
                    ui.small(&n.phase);
                    if let Some(at) = n.alarm.and_then(|t| Local.timestamp_opt(t, 0).single()) {
                        ui.label(format!("{} · {}", n.task, at.format("%H:%M %d/%m/%Y")));
                    }
                    if ui.small_button("Xoá ghi chú").clicked() {
                        self.editor.delete = Some((self.editor.folder, Some(n.id)))
                    }
                }
            }
            if let Some((fid, nid)) = self.editor.delete {
                ui.separator();
                ui.label(if nid.is_some() {
                    "Xoá ghi chú này?"
                } else {
                    "Xoá thư mục và các ghi chú bên trong?"
                });
                ui.horizontal(|ui| {
                    if ui.button("Quay lại").clicked() {
                        self.editor.delete = None
                    }
                    if ui.button("Xác nhận xoá").clicked() {
                        if let Err(e) = self.delete_notes(fid, nid) {
                            self.editor.error = e
                        }
                        self.editor.delete = None;
                    }
                });
            }
        });
    }
    fn services(&self) -> Vec<(String, String)> {
        SERVICES
            .iter()
            .map(|(n, u)| (n.to_string(), u.to_string()))
            .chain(
                self.saved
                    .prefs
                    .sites
                    .iter()
                    .map(|s| (s.name.clone(), s.url.clone())),
            )
            .collect()
    }
    fn action(&mut self, key: String) {
        self.menu = false;
        if key == "notes" {
            self.open_notes(None);
        } else {
            if self.bubble.is_none() || self.web.is_hidden() {
                self.web_origin = None;
            }
            self.bubble = Some(key);
            self.web.set_hidden(false);
        }
    }
    fn companion(&mut self, ctx: &Context, now: u64) {
        let due = self.due_note();
        let display = self.saved.prefs.display;
        if display == DisplayMode::Hidden
            || (display == DisplayMode::Session && self.flow.is_none() && due.is_none())
        {
            self.menu = false;
            return;
        }
        let mut scale = ctx.pixels_per_point();
        let mut area = platform::work_area("Café Mây · Chibi", scale);
        let size = vec2(150., 152.);
        let origin = self
            .pet_pos
            .unwrap_or(pos2(area.right() - 215., area.bottom() - size.y - 138.));
        let mut pet = Rect::from_min_size(origin, size);
        let title = "Café Mây · Chibi";
        let mut builder = floating(title, size).with_position(origin);
        // Initial position is a hint; OS coordinates take precedence throughout dragging.
        builder = builder.with_active(false);
        ctx.show_viewport_immediate(ViewportId::from_hash_of("chibi"), builder, |c, _| {
            scale = c.pixels_per_point();
            area = platform::work_area(title, scale);
            if let Some(r) = c.input(|i| i.viewport().outer_rect) {
                pet = r;
                if !area.intersects(r) {
                    pet = Rect::from_min_size(area.center() - size / 2., size);
                    c.send_viewport_cmd(ViewportCommand::OuterPosition(pet.min));
                    self.pet_dragged = true;
                }
            }
            CentralPanel::default().frame(Frame::NONE).show(c, |ui| {
                let (r, hit) = ui.allocate_exact_size(ui.available_size(), Sense::click_and_drag());
                let rest = self.flow.as_ref().is_some_and(|f| f.read(now).is_rest != 0);
                self.art.paint(
                    ui.painter(),
                    r,
                    false,
                    self.time(),
                    rest,
                    self.jump
                        .filter(|_| !self.reduced)
                        .map(|t| t.elapsed().as_secs_f32()),
                );
                if hit.drag_started() {
                    self.menu = false;
                    self.click_due = None;
                    self.pet_dragged = true;
                    c.send_viewport_cmd(ViewportCommand::StartDrag)
                }
                if hit.secondary_clicked() {
                    self.click_due = None;
                    self.menu ^= true;
                    self.menu_pointer_down = platform::mouse_button_down();
                }
                if hit.double_clicked() {
                    self.click_due = None;
                    self.action(if display == DisplayMode::Assistant {
                        self.saved.prefs.double_click.clone()
                    } else {
                        "notes".into()
                    })
                } else if hit.clicked() && self.bubble.is_some() {
                    self.click_due = Some(Instant::now() + platform::double_click_delay())
                }
            });
        });
        if self.pet_dragged && self.pet_pos != Some(pet.min) {
            self.pet_pos = Some(pet.min);
            self.web_origin = None;
            self.last_layout = Some((
                pet.min,
                Vec2::from(self.saved.prefs.web_size),
                Instant::now(),
            ));
        }
        let snapshot = self
            .flow
            .as_ref()
            .map(|f| (f.folder.name.clone(), f.read(now), f.paused_at.is_some()));
        let chat = self.chat.clone();
        if snapshot.is_some() || chat.is_some() || self.review.is_some() {
            let h =
                72. + if snapshot.as_ref().is_some_and(|(_, s, _)| s.due != 0) {
                    64.
                } else {
                    0.
                } + if chat.is_some() { 60. } else { 0. }
                    + if self.review.is_some() { 65. } else { 0. };
            let s = vec2(220., h);
            let pos = beside(pet, s, area, false);
            ctx.show_viewport_immediate(
                ViewportId::from_hash_of("above"),
                floating("Café Mây · Đồng hồ", s).with_position(pos),
                |c, _| {
                    CentralPanel::default().frame(Frame::NONE).show(c, |ui| {
                        card().show(ui, |ui| {
                            if let Some((name, s, paused)) = &snapshot {
                                ui.label(if *paused {
                                    "Tạm dừng"
                                } else if s.due != 0 && s.is_rest != 0 {
                                    "Học bài thôi"
                                } else if s.due != 0 {
                                    "Nghỉ ngơi thôi"
                                } else if s.is_rest != 0 {
                                    "Nghỉ ngơi"
                                } else {
                                    name
                                });
                                ui.label(RichText::new(clock(*s)).size(21.));
                                if s.due != 0
                                    && !*paused
                                    && primary(
                                        ui,
                                        if s.is_rest != 0 {
                                            "Bắt đầu học"
                                        } else {
                                            "Bắt đầu nghỉ"
                                        },
                                    )
                                {
                                    self.confirm(now)
                                }
                            }
                            self.review_buttons(ui);
                            if let Some((line, end)) = &chat {
                                let elapsed = now.saturating_sub(end.saturating_sub(10_000));
                                if elapsed < 600 && !self.reduced {
                                    ui.label("● ".repeat(1 + (elapsed / 200) as usize));
                                } else if ui.add(Button::new(line)).clicked() {
                                    self.chat = None
                                }
                            }
                        });
                    });
                },
            );
        }
        if self.menu || due.is_some() {
            let mut actions = Vec::new();
            if self.menu {
                let down = platform::mouse_button_down();
                if down && !self.menu_pointer_down && !platform::pointer_on_pet_menu() {
                    self.menu = false;
                }
                self.menu_pointer_down = down;
            }
            if self.menu {
                actions.push(("Ghi chú".to_owned(), "notes".to_owned()));
                actions.extend(SERVICES.iter().map(|(n, u)| (n.to_string(), u.to_string())));
                actions.push(("+".into(), String::new()));
                actions.extend(
                    self.saved
                        .prefs
                        .sites
                        .iter()
                        .map(|s| (s.name.clone(), s.url.clone())),
                );
            } else if due.is_none() {
                return;
            }
            let rows = actions.len().div_ceil(2).min(5);
            let s = vec2(
                216.,
                (rows as f32 * 50. + 20. + if due.is_some() { 96. } else { 0. }).min(area.height()),
            );
            let pos = beside(pet, s, area, true);
            ctx.show_viewport_immediate(
                ViewportId::from_hash_of("foot"),
                floating("Café Mây · Tác vụ", s).with_position(pos),
                |c, _| {
                    CentralPanel::default().frame(card()).show(c, |ui| {
                        ScrollArea::vertical().show(ui, |ui| {
                            if let Some(n) = &due {
                                ui.label(&n.task);
                                if primary(ui, "Đã xem") {
                                    self.ack(n.id)
                                }
                            }
                            for row in actions.chunks(2) {
                                ui.columns(2, |cols| {
                                    for (col, (name, key)) in cols.iter_mut().zip(row) {
                                        col.add_enabled_ui(
                                            key != "notes" || self.saved.prefs.notes,
                                            |ui| {
                                                let click = ui
                                                    .add_sized(
                                                        [ui.available_width(), 46.],
                                                        Button::new(
                                                            RichText::new(name)
                                                                .color(Color32::WHITE),
                                                        )
                                                        .truncate()
                                                        .fill(SEA)
                                                        .corner_radius(12),
                                                    )
                                                    .on_hover_text(if key.is_empty() {
                                                        "Thêm nút web".to_owned()
                                                    } else {
                                                        name.clone()
                                                    });
                                                if click.clicked() {
                                                    if key.is_empty() {
                                                        self.site_form = Some(SiteEntryFrom::Pet);
                                                        self.menu = false;
                                                    } else {
                                                        self.action(key.clone());
                                                    }
                                                }
                                            },
                                        );
                                    }
                                });
                            }
                        });
                    });
                },
            );
        }
    }
    fn windows(&mut self, ctx: &Context, now: u64) {
        if self.editor.open {
            let b = ViewportBuilder::default()
                .with_title("Café Mây · Ghi chú")
                .with_inner_size([440., 420.])
                .with_min_inner_size([310., 280.])
                .with_always_on_top();
            ctx.show_viewport_immediate(ViewportId::from_hash_of("notes"), b, |c, _| {
                if c.input(|i| i.viewport().close_requested()) {
                    self.editor.open = false
                }
                CentralPanel::default().show(c, |ui| self.notebook(ui));
            });
        }
        if let Some(from) = self.site_form {
            let b = ViewportBuilder::default()
                .with_title("Café Mây · Thêm web")
                .with_inner_size([340., 200.])
                .with_always_on_top();
            ctx.show_viewport_immediate(ViewportId::from_hash_of("site"), b, |c, _| {
                if c.input(|i| i.viewport().close_requested()) {
                    self.site_form = None;
                }
                CentralPanel::default().show(c, |ui| {
                    ui.label("Tên nút");
                    ui.text_edit_singleline(&mut self.site_name);
                    ui.label("Đường dẫn web");
                    ui.text_edit_singleline(&mut self.site_url);
                    if primary(ui, "Lưu") {
                        match self.saved.prefs.save_site(&self.site_name, &self.site_url) {
                            Ok(saved_url) => {
                                self.site_form = None;
                                match from {
                                    SiteEntryFrom::Bubble => self.action(saved_url),
                                    SiteEntryFrom::Pet => self.menu = true,
                                    SiteEntryFrom::Settings => {}
                                }
                                self.site_name.clear();
                                self.site_url.clear();
                                self.error.clear();
                                self.save();
                            }
                            Err(e) => self.error = e,
                        }
                    }
                    if !self.error.is_empty() {
                        ui.colored_label(RED, &self.error);
                    }
                });
            });
        }
        if self.finishing {
            Window::new("Lưu ghi chú của phiên?")
                .collapsible(false)
                .show(ctx, |ui| {
                    if primary(ui, "Lưu vào thư mục phiên") {
                        self.finish(now, true)
                    }
                    if ui.button("Bỏ ghi chú và kết thúc").clicked() {
                        self.finish(now, false)
                    }
                    if ui.button("Quay lại phiên").clicked() {
                        self.finishing = false;
                        self.quit_after = false;
                        if self.resume_if_cancelled {
                            if let Some(f) = &mut self.flow {
                                f.pause(now)
                            }
                        }
                    }
                });
        }
    }
    fn browser(&mut self, ctx: &Context) {
        let Some(url) = self.bubble.clone() else {
            return;
        };
        let area = platform::work_area("Café Mây · Chibi", ctx.pixels_per_point());
        let s = Vec2::from(self.saved.prefs.web_size)
            .min(area.size())
            .max(vec2(380., 300.));
        let pet = self
            .pet_pos
            .unwrap_or(area.right_bottom() - vec2(215., 290.));
        let portrait = Rect::from_min_size(pet, vec2(150., 152.));
        let left = portrait.left() - area.left();
        let right = area.right() - portrait.right();
        let x = if right >= left {
            portrait.right()
        } else {
            portrait.left() - s.x
        };
        let pos = pos2(
            x.clamp(area.left(), (area.right() - s.x).max(area.left())),
            (portrait.center().y - s.y / 2.)
                .clamp(area.top(), (area.bottom() - s.y).max(area.top())),
        );
        let b = floating(crate::web::TITLE, s)
            .with_resizable(true)
            .with_min_inner_size([380., 300.])
            .with_max_inner_size(area.size().max(vec2(380., 300.)))
            .with_position(self.web_origin.unwrap_or(pos))
            .with_visible(!self.web.is_hidden());
        ctx.show_viewport_immediate(ViewportId::from_hash_of("web"), b, |c, _| {
            if c.input(|i| i.viewport().close_requested()) {
                self.web.close();
                self.bubble = None;
                return;
            }
            if self.web.is_hidden() {
                return;
            }
            CentralPanel::default()
                .frame(
                    card()
                        .corner_radius(20)
                        .outer_margin(Margin::symmetric(12, 4)),
                )
                .show(c, |ui| {
                    let win = c.screen_rect().size();
                    if let Some(r) = c.input(|i| i.viewport().outer_rect) {
                        self.web_origin = Some(r.min);
                    }
                    if (win - Vec2::from(self.saved.prefs.web_size)).length() > 1. {
                        self.saved.prefs.web_size = win.into();
                        self.last_layout = Some((self.pet_pos.unwrap_or(pet), win, Instant::now()));
                    }
                    let anchor = portrait.center() - self.web_origin.unwrap_or(pos);
                    let left = anchor.x < win.x / 2.;
                    let (edge, tip) = if left {
                        (13., 0.)
                    } else {
                        (win.x - 13., win.x)
                    };
                    let y = anchor.y.clamp(32., (win.y - 32.).max(32.));
                    c.layer_painter(LayerId::background())
                        .add(Shape::convex_polygon(
                            vec![pos2(edge, y - 11.), pos2(tip, y), pos2(edge, y + 11.)],
                            CREAM,
                            Stroke::NONE,
                        ));
                    let sites = self.services();
                    let label = sites
                        .iter()
                        .find(|(_, u)| u == &url)
                        .map_or("Web", |(n, _)| n.as_str())
                        .to_owned();
                    ui.horizontal(|ui| {
                        let drag = ui.add(Label::new("☕").sense(Sense::drag()));
                        if drag.drag_started() {
                            c.send_viewport_cmd(ViewportCommand::StartDrag)
                        }
                        if ui.button(format!("{label} ▾")).clicked() {
                            self.choose_page ^= true;
                            self.choose_size = false;
                        }
                        if ui.button("+").clicked() {
                            self.site_form = Some(SiteEntryFrom::Bubble)
                        }
                        if ui.button("Cỡ").clicked() {
                            self.choose_size ^= true;
                            self.choose_page = false;
                        }
                        if ui.button("−").clicked() {
                            self.web.set_hidden(true)
                        }
                        if ui.button("×").clicked() {
                            self.web.close();
                            self.bubble = None;
                        }
                    });
                    if self.choose_page {
                        ui.horizontal_wrapped(|ui| {
                            for (name, key) in sites {
                                if ui.selectable_label(key == url, name).clicked() {
                                    self.bubble = Some(key);
                                    self.choose_page = false;
                                }
                            }
                        });
                    }
                    if self.choose_size {
                        ui.horizontal(|ui| {
                            for (label, size) in [
                                ("Nhỏ", [390., 360.]),
                                ("Vừa", [520., 560.]),
                                ("Lớn", [820., 720.]),
                            ] {
                                if ui.button(label).clicked() {
                                    c.send_viewport_cmd(ViewportCommand::InnerSize(
                                        Vec2::from(size).min(area.size()),
                                    ));
                                    self.choose_size = false;
                                }
                            }
                        });
                    }
                    if self.bubble.is_none() || self.web.is_hidden() {
                        return;
                    }
                    let top = ui.cursor().top() + 3.;
                    let bottom = c.screen_rect().bottom() - 32.;
                    let scale = c.pixels_per_point();
                    self.web.show(
                        crate::web::TITLE,
                        self.bubble.as_deref().unwrap(),
                        [
                            (20. * scale) as i32,
                            (top * scale) as i32,
                            ((win.x - 40.) * scale) as i32,
                            ((bottom - top) * scale) as i32,
                        ],
                    );
                    if let Some(msg) = &self.web.error {
                        ui.colored_label(RED, msg);
                        if ui.button("Thử lại").clicked() {
                            self.web.remove(&url);
                        }
                    }
                    ui.scope_builder(
                        UiBuilder::new().max_rect(Rect::from_min_max(
                            pos2(20., bottom),
                            pos2(win.x - 20., win.y - 4.),
                        )),
                        |ui| {
                            ui.horizontal(|ui| {
                                if ui.button("Tải lại").clicked() {
                                    self.web.reload();
                                }
                                ui.hyperlink_to("Mở trong trình duyệt", &url);
                                ui.with_layout(Layout::right_to_left(Align::Center), |ui| {
                                    if ui
                                        .add(Label::new("◢").sense(Sense::drag()))
                                        .on_hover_cursor(CursorIcon::ResizeNwSe)
                                        .drag_started()
                                    {
                                        c.send_viewport_cmd(ViewportCommand::BeginResize(
                                            ResizeDirection::SouthEast,
                                        ));
                                    }
                                });
                            });
                        },
                    );
                });
        });
    }
}
#[derive(Clone, Copy)]
enum Tool {
    Notes,
    Settings,
    Sound(bool),
}
fn tool_button(ui: &mut Ui, icon: Tool) -> Response {
    let (label, color) = match icon {
        Tool::Notes => ("Ghi chú", INK),
        Tool::Settings => ("Cài đặt", CREAM),
        Tool::Sound(true) => ("Tắt chuông", CREAM),
        Tool::Sound(false) => ("Bật chuông", CREAM),
    };
    let (rect, response) = ui.allocate_exact_size(vec2(36., 28.), Sense::click());
    response.widget_info(|| WidgetInfo::labeled(WidgetType::Button, true, label));
    let p = ui.painter();
    let c = rect.center();
    let pen = Stroke::new(1.7_f32, color);
    if !matches!(icon, Tool::Notes) {
        p.rect_filled(
            rect,
            14.,
            Color32::from_white_alpha(if response.hovered() { 80 } else { 40 }),
        );
    }
    match icon {
        Tool::Notes => {
            p.rect_stroke(
                Rect::from_center_size(c, vec2(15., 17.)),
                2.,
                pen,
                StrokeKind::Inside,
            );
            for (y, w) in [(-4., 8.), (0., 8.), (4., 5.)] {
                p.line_segment([c + vec2(-4., y), c + vec2(-4. + w, y)], pen);
            }
        }
        Tool::Settings => {
            p.circle_stroke(c, 6., Stroke::new(3_f32, color));
            p.circle_stroke(c, 2., pen);
            for i in 0..8 {
                let v = Vec2::angled(i as f32 * std::f32::consts::TAU / 8.);
                p.line_segment([c + v * 6., c + v * 9.], Stroke::new(3_f32, color));
            }
        }
        Tool::Sound(enabled) => {
            p.add(Shape::convex_polygon(
                [
                    (-8., -3.),
                    (-4., -3.),
                    (1., -7.),
                    (1., 7.),
                    (-4., 3.),
                    (-8., 3.),
                ]
                .map(|(x, y)| c + vec2(x, y))
                .to_vec(),
                color,
                Stroke::NONE,
            ));
            if enabled {
                for radius in [5., 8.] {
                    let points = (0..=8)
                        .map(|i| c + Vec2::angled((i as f32 - 4.) * 0.20) * radius)
                        .collect();
                    p.add(Shape::line(points, pen));
                }
            } else {
                for sign in [-1., 1.] {
                    p.line_segment([c + vec2(4., -3. * sign), c + vec2(9., 3. * sign)], pen);
                }
            }
        }
    }
    response.on_hover_text(label)
}
fn scene_shade(p: &Painter, r: Rect) {
    let mut mesh = Mesh::default();
    for (fraction, opacity) in [(0., 140), (0.33, 0), (0.67, 0), (1., 128)] {
        let y = r.top() + r.height() * fraction;
        for x in [r.left(), r.right()] {
            mesh.colored_vertex(pos2(x, y), Color32::from_black_alpha(opacity));
        }
    }
    for i in [0, 2, 4] {
        mesh.add_triangle(i, i + 1, i + 2);
        mesh.add_triangle(i + 2, i + 1, i + 3);
    }
    p.add(mesh);
}
fn flow_bars(ui: &mut Ui) {
    let (r, _) = ui.allocate_exact_size(vec2(ui.available_width(), 7.), Sense::hover());
    let width = ((r.width() - 7. * 5. - 54.) / 4.).max(1.);
    let mut x = r.left();
    for i in 0..4 {
        for (w, color) in [
            (width, SEA.gamma_multiply(0.75)),
            (
                if i == 3 { 24. } else { 10. },
                Color32::from_rgb(247, 199, 112),
            ),
        ] {
            ui.painter().rect_filled(
                Rect::from_min_size(pos2(x, r.top()), vec2(w, 7.)),
                3.,
                color,
            );
            x += w + 5.;
        }
    }
}
fn floating(title: &str, size: Vec2) -> ViewportBuilder {
    ViewportBuilder::default()
        .with_title(title)
        .with_inner_size(size)
        .with_decorations(false)
        .with_resizable(false)
        .with_transparent(true)
        .with_always_on_top()
        .with_taskbar(false)
        .with_active(false)
}
fn beside(pet: Rect, size: Vec2, area: Rect, below: bool) -> Pos2 {
    let under = pet.bottom() + 3.;
    let above = pet.top() - size.y - 3.;
    let (x, y) = if below && under + size.y <= area.bottom() {
        (pet.center().x - size.x / 2., under)
    } else if !below && above >= area.top() {
        (pet.center().x - size.x / 2., above)
    } else if below && above >= area.top() {
        (pet.center().x - size.x / 2., above)
    } else {
        (
            if pet.right() + size.x < area.right() {
                pet.right()
            } else {
                pet.left() - size.x
            },
            pet.top(),
        )
    };
    pos2(
        x.clamp(area.left(), (area.right() - size.x).max(area.left())),
        y.clamp(area.top(), (area.bottom() - size.y).max(area.top())),
    )
}
impl eframe::App for Cafe {
    fn clear_color(&self, _: &Visuals) -> [f32; 4] {
        [0.; 4]
    }
    fn update(&mut self, ctx: &Context, _: &mut eframe::Frame) {
        let now = platform::awake_ms();
        if ctx.input(|i| i.viewport().close_requested()) && self.flow.is_some() {
            ctx.send_viewport_cmd(ViewportCommand::CancelClose);
            if !self.finishing {
                self.request_finish(now, true)
            }
        }
        if self.click_due.is_some_and(|t| Instant::now() >= t) {
            self.click_due = None;
            if self.web.is_hidden() {
                self.web_origin = None;
            }
            self.web.set_hidden(!self.web.is_hidden())
        }
        self.tick(now);
        let minimized = ctx.input(|i| i.viewport().minimized == Some(true));
        if !minimized {
            self.desk(ctx, now);
        }
        if self.saved.prefs.display == DisplayMode::Hidden {
            if let Some(n) = self.due_note() {
                Window::new("Nhắc việc").show(ctx, |ui| {
                    ui.label(n.task);
                    if primary(ui, "Đã xem") {
                        self.ack(n.id)
                    }
                });
            }
        }
        self.settings(ctx, now);
        self.companion(ctx, now);
        self.shade
            .update(self.chat.is_some() && self.saved.prefs.spotlight);
        self.browser(ctx);
        self.windows(ctx, now);
        if let Some((origin, size, changed)) = self.last_layout {
            if changed.elapsed() >= Duration::from_millis(350)
                || ctx.input(|i| i.viewport().close_requested())
            {
                self.saved.prefs.pet_origin = Some(origin.into());
                self.saved.prefs.web_size = size.into();
                self.last_layout = None;
                self.save();
            }
        }
        if self.quit_after && self.flow.is_none() {
            ctx.send_viewport_cmd(ViewportCommand::Close)
        }
        let animating = !self.reduced
            && (!minimized
                || self.saved.prefs.display == DisplayMode::Assistant
                || self.saved.prefs.display == DisplayMode::Session
                    && (self.flow.is_some() || self.due_note().is_some()));
        let wall = Local::now().timestamp();
        let alarm_delay = self
            .saved
            .alarms
            .iter()
            .filter_map(|n| n.alarm)
            .filter(|t| *t > wall)
            .min()
            .map_or(Duration::from_secs(3600), |t| {
                Duration::from_secs((t - wall) as u64)
            });
        let delay = if animating {
            Duration::from_millis(42)
        } else if self.flow.as_ref().is_some_and(|f| f.paused_at.is_none())
            || self.last_layout.is_some()
            || self.click_due.is_some()
        {
            Duration::from_millis(350)
        } else if self.saved.prefs.chat && self.saved.prefs.display == DisplayMode::Assistant {
            Duration::from_millis(
                self.chat
                    .as_ref()
                    .map_or(self.next_chat, |c| c.1)
                    .saturating_sub(now)
                    .max(1),
            )
        } else {
            Duration::from_secs(3600)
        };
        let delay = if self.menu {
            delay.min(Duration::from_millis(50))
        } else {
            delay
        };
        ctx.request_repaint_after(delay.min(alarm_delay));
    }
}
