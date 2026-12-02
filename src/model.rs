use crate::clock::*;
use chrono::{Local, TimeZone};
use serde::{Deserialize, Serialize};
use std::{
    fs, io,
    path::{Path, PathBuf},
};
use uuid::Uuid;

#[derive(Clone, Copy, Debug, PartialEq, Eq, Serialize, Deserialize, Default)]
pub enum DisplayMode {
    Hidden,
    #[default]
    Session,
    Assistant,
}

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
pub struct Site {
    pub name: String,
    pub url: String,
}
pub const SERVICES: [(&str, &str); 3] = [
    ("ChatGPT", "https://chatgpt.com/"),
    ("Gemini", "https://gemini.google.com/"),
    ("Messenger", "https://www.facebook.com/messages"),
];

#[derive(Clone, PartialEq, Serialize, Deserialize)]
#[serde(default)]
pub struct Prefs {
    pub minutes: u32,
    pub manual: bool,
    pub short: u32,
    pub long: u32,
    pub chimes: bool,
    pub display: DisplayMode,
    pub notes: bool,
    pub chat: bool,
    pub interval: u32,
    pub lines: Vec<String>,
    pub random: bool,
    pub spotlight: bool,
    pub sites: Vec<Site>,
    pub double_click: String,
    pub pet_origin: Option<[f32; 2]>,
    pub web_size: [f32; 2],
}
impl Default for Prefs {
    fn default() -> Self {
        Self {
            minutes: 25,
            manual: false,
            short: 5,
            long: 15,
            chimes: true,
            display: DisplayMode::Session,
            notes: true,
            chat: false,
            interval: 10,
            lines: vec!["Nhớ thả lỏng vai một chút nhé!".into()],
            random: false,
            spotlight: false,
            sites: vec![],
            double_click: "notes".into(),
            pet_origin: None,
            web_size: [520., 560.],
        }
    }
}
impl Prefs {
    pub fn breaks(&self) -> (u32, u32) {
        if self.manual {
            (self.short.clamp(1, 120), self.long.clamp(1, 120))
        } else {
            (0, 0)
        }
    }
    pub fn save_site(&mut self, name: &str, input: &str) -> Result<String, String> {
        let name = name.trim();
        let input = input.trim();
        if name.is_empty() || input.is_empty() || input.chars().any(char::is_whitespace) {
            return Err("Nhập tên nút và đường dẫn web hợp lệ.".into());
        }
        let supplied = if input.contains("://") {
            input.to_owned()
        } else {
            format!("https://{input}")
        };
        let url = url::Url::parse(&supplied).map_err(|_| "Đường dẫn không hợp lệ.")?;
        if !matches!(url.scheme(), "http" | "https")
            || url.host_str().is_none()
            || !url.username().is_empty()
            || url.password().is_some()
        {
            return Err("Chỉ dùng địa chỉ HTTP hoặc HTTPS.".into());
        }
        let key = url.to_string();
        if SERVICES.iter().any(|s| s.1 == key) {
            return Err("Trang này đã có nút mặc định.".into());
        }
        self.sites.retain(|site| site.url != key);
        self.sites.insert(
            0,
            Site {
                name: name.into(),
                url: key.clone(),
            },
        );
        Ok(key)
    }
    pub fn remove_site(&mut self, url: &str) {
        self.sites.retain(|s| s.url != url);
        if self.double_click == url {
            self.double_click = if self.notes { "notes" } else { SERVICES[0].1 }.into()
        }
    }
}
#[derive(Clone, Serialize, Deserialize)]
pub struct Note {
    pub id: Uuid,
    pub phase: String,
    pub text: String,
    pub task: String,
    pub alarm: Option<i64>,
}
#[derive(Clone, Serialize, Deserialize)]
pub struct Folder {
    pub id: Uuid,
    pub name: String,
    pub created: i64,
    pub notes: Vec<Note>,
}
impl Folder {
    pub fn new(name: String) -> Self {
        Self {
            id: Uuid::new_v4(),
            name,
            created: Local::now().timestamp(),
            notes: vec![],
        }
    }
    pub fn relative_dir(&self) -> String {
        let safe: String = self
            .name
            .chars()
            .take(48)
            .map(|c| {
                if c.is_control() || r#"<>:"/\|?*"#.contains(c) {
                    '-'
                } else {
                    c
                }
            })
            .collect();
        format!("{} — {}", safe.trim_matches([' ', '.']), self.id)
    }
}
#[derive(Clone, Serialize, Deserialize)]
pub struct Recap {
    pub name: String,
    pub study: u64,
    pub rest: u64,
    pub completed: u64,
}
#[derive(Clone, Default, Serialize, Deserialize)]
#[serde(default)]
pub struct Saved {
    pub prefs: Prefs,
    pub alarms: Vec<Note>,
    pub recap: Option<Recap>,
}
pub struct Files {
    pub root: PathBuf,
}
impl Files {
    pub fn load(&self) -> io::Result<Saved> {
        match fs::read(self.root.join("settings.json")) {
            Ok(bytes) => Ok(serde_json::from_slice(&bytes)?),
            Err(e) if e.kind() == io::ErrorKind::NotFound => Ok(Saved::default()),
            Err(e) => Err(e),
        }
    }
    pub fn save(&self, saved: &Saved) -> io::Result<()> {
        atomic(
            &self.root.join("settings.json"),
            &serde_json::to_vec(saved)?,
        )
    }
    pub fn folders(&self) -> io::Result<Vec<Folder>> {
        let base = self.root.join("Sessions");
        if !base.exists() {
            return Ok(vec![]);
        }
        let mut folders = vec![];
        for entry in fs::read_dir(base)? {
            let path = entry?.path().join("notes.json");
            if path.is_file() {
                folders.push(serde_json::from_slice::<Folder>(&fs::read(path)?)?)
            }
        }
        folders.sort_by_key(|f| std::cmp::Reverse(f.created));
        Ok(folders)
    }
    pub fn archive(&self, f: &Folder) -> io::Result<()> {
        atomic(
            &self
                .root
                .join("Sessions")
                .join(f.relative_dir())
                .join("notes.json"),
            &serde_json::to_vec_pretty(f)?,
        )
    }
    pub fn delete(&self, f: &Folder) -> io::Result<()> {
        let dir = self.root.join("Sessions").join(f.relative_dir());
        fs::remove_file(dir.join("notes.json"))?;
        let _ = fs::remove_dir(dir);
        Ok(())
    }
}
fn atomic(path: &Path, data: &[u8]) -> io::Result<()> {
    use std::io::Write;
    fs::create_dir_all(path.parent().unwrap())?;
    let tmp = path.with_extension(format!("{}.tmp", Uuid::new_v4()));
    let result = (|| {
        let mut f = fs::File::create_new(&tmp)?;
        f.write_all(data)?;
        f.sync_all()?;
        drop(f);
        fs::rename(&tmp, path)
    })();
    if result.is_err() {
        let _ = fs::remove_file(&tmp);
    }
    result
}
pub fn alarm_time(day: &str, time: &str) -> Result<i64, String> {
    let dt = chrono::NaiveDateTime::parse_from_str(&format!("{day} {time}"), "%d/%m/%Y %H:%M")
        .map_err(|_| "Nhập ngày dd/mm/yyyy và giờ HH:mm.")?;
    let local = Local
        .from_local_datetime(&dt)
        .single()
        .ok_or("Giờ địa phương không xác định.")?;
    if local <= Local::now() {
        return Err("Chọn thời gian trong tương lai.".into());
    }
    Ok(local.timestamp())
}
pub struct Flow {
    inner: Session,
    pub folder: Folder,
    pub paused_at: Option<u64>,
    excluded: u64,
}
impl Flow {
    pub fn new(name: &str, minutes: u32, now: u64) -> Self {
        let name = if name.trim().is_empty() {
            "Phiên học của mình"
        } else {
            name.trim()
        };
        Self {
            inner: cafe_start(minutes, now),
            folder: Folder::new(name.into()),
            paused_at: None,
            excluded: 0,
        }
    }
    pub fn stamp(&self, now: u64) -> u64 {
        self.paused_at.unwrap_or(now).saturating_sub(self.excluded)
    }
    pub fn read(&self, now: u64) -> Snapshot {
        cafe_read(&self.inner, self.stamp(now))
    }
    pub fn pause(&mut self, now: u64) {
        match self.paused_at.take() {
            Some(p) => self.excluded += now.saturating_sub(p),
            None => self.paused_at = Some(now),
        }
    }
    pub fn take_chime(&mut self, now: u64) -> bool {
        let t = self.stamp(now);
        self.paused_at.is_none() && cafe_take_alert(&mut self.inner, t) != 0
    }
    pub fn confirm(&mut self, now: u64, p: &Prefs) -> bool {
        let t = self.stamp(now);
        let (s, l) = p.breaks();
        self.paused_at.is_none() && cafe_confirm_with_breaks(&mut self.inner, t, s, l) != 0
    }
    pub fn finish(&mut self, now: u64) -> Recap {
        let t = self.stamp(now);
        let s = cafe_stop(&mut self.inner, t);
        Recap {
            name: self.folder.name.clone(),
            study: s.study,
            rest: s.rest,
            completed: s.completed,
        }
    }
}
pub fn phase(s: Snapshot) -> String {
    format!(
        "Flow {} · {}",
        s.completed + u64::from(s.is_rest == 0),
        if s.is_rest != 0 { "Nghỉ" } else { "Học" }
    )
}
pub fn duration(ms: u64) -> String {
    let s = ms / 1000;
    if s >= 3600 {
        format!("{}:{:02}:{:02}", s / 3600, s / 60 % 60, s % 60)
    } else {
        format!("{:02}:{:02}", s / 60, s % 60)
    }
}
pub fn clock(s: Snapshot) -> String {
    if s.due != 0 {
        format!("+{}", duration(s.elapsed - s.target))
    } else {
        duration((s.target - s.elapsed).div_ceil(1000) * 1000)
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn pause_overtime() {
        let mut f = Flow::new("Test", 1, 100);
        f.pause(30_100);
        assert!(!f.take_chime(100_100));
        f.pause(130_100);
        assert!(f.take_chime(160_100));
        assert!(!f.take_chime(161_100));
        assert!(f.confirm(170_100, &Prefs::default()));
        f.pause(185_100);
        let r = f.finish(900_100);
        assert_eq!((r.study, r.rest, r.completed), (70_000, 15_000, 1));
    }
    #[test]
    fn saved_and_folders() {
        let files = Files {
            root: std::env::temp_dir().join(Uuid::new_v4().to_string()),
        };
        let mut s = Saved::default();
        let url = s.prefs.save_site("Học", "example.org").unwrap();
        s.prefs.double_click = url.clone();
        files.save(&s).unwrap();
        let mut loaded = files.load().unwrap();
        loaded.prefs.remove_site(&url);
        files.save(&loaded).unwrap();
        assert_eq!(files.load().unwrap().prefs.double_click, "notes");
        let folder = Folder::new("../A/B".into());
        files.archive(&folder).unwrap();
        assert_eq!(files.folders().unwrap()[0].id, folder.id);
        files.delete(&folder).unwrap();
        assert!(files.folders().unwrap().is_empty());
        fs::remove_dir_all(files.root).unwrap();
    }

    #[test]
    fn manual_breaks_preserve_phase_identity_and_overtime() {
        let mut f = Flow::new("Tiếng Nhật", 1, 0);
        let p = Prefs {
            manual: true,
            short: 2,
            long: 4,
            ..Default::default()
        };
        let mut start = 0;
        for i in 1..=4 {
            assert_eq!(phase(f.read(start)), format!("Flow {i} · Học"));
            assert_eq!(clock(f.read(start + 65_000)), "+00:05");
            assert!(f.confirm(start + 65_000, &p));
            let rest = f.read(start + 65_000);
            assert_eq!(phase(rest), format!("Flow {i} · Nghỉ"));
            assert_eq!(rest.target, if i == 4 { 240_000 } else { 120_000 });
            start += 65_000 + rest.target;
            assert!(f.confirm(start, &p));
        }
    }

    #[test]
    fn discarded_drafts_leave_reminders_and_standalone_folders() {
        let files = Files {
            root: std::env::temp_dir().join(Uuid::new_v4().to_string()),
        };
        let mut independent = Folder::new("Ngoài phiên".into());
        let note = Note {
            id: Uuid::new_v4(),
            phase: "Flow 1 · Học".into(),
            text: "Ôn từ vựng".into(),
            task: "Ôn bài".into(),
            alarm: Some(1_900_000_000),
        };
        independent.notes.push(Note {
            id: Uuid::new_v4(),
            alarm: None,
            ..note.clone()
        });
        files.archive(&independent).unwrap();
        let mut flow = Flow::new("Phiên thử", 1, 0);
        flow.folder.notes.push(note.clone());
        let saved = Saved {
            alarms: vec![note.clone()],
            recap: Some(flow.finish(65_000)),
            ..Default::default()
        };
        files.save(&saved).unwrap();
        drop(flow);
        assert_eq!(files.load().unwrap().alarms[0].id, note.id);
        assert_eq!(files.folders().unwrap().len(), 1);
        assert_eq!(files.folders().unwrap()[0].id, independent.id);
        fs::remove_dir_all(files.root).unwrap();
    }
}
