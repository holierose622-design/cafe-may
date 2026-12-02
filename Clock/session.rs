//! All timestamps are monotonic awake milliseconds supplied by the host.
const MINUTE: u64 = 60_000;

#[repr(C)]
#[derive(Debug, Copy, Clone)]
pub struct Session {
    phase_start: u64,
    study_ms: u64,
    rest_ms: u64,
    target: u64,
    study_target: u64,
    completed: u64,
    is_rest: u8,
    alerted: u8,
    active: u8,
}

#[repr(C)]
#[derive(Debug, Copy, Clone)]
pub struct Snapshot {
    elapsed: u64,
    target: u64,
    study: u64,
    rest: u64,
    completed: u64,
    is_rest: u8,
    due: u8,
}

#[no_mangle]
pub extern "C" fn cafe_start(minutes: u32, now: u64) -> Session {
    let target = u64::from(minutes.clamp(1, 120)) * MINUTE;
    Session { phase_start: now, study_ms: 0, rest_ms: 0, target, study_target: target,
              completed: 0, is_rest: 0, alerted: 0, active: 1 }
}

// Round elapsed study to the nearest minute before allocating one break minute per
// five minutes of effort. A few seconds spent clicking should not add a whole minute.
#[no_mangle]
pub extern "C" fn cafe_break_ms(study_ms: u64, completed: u64) -> u64 {
    let minutes = study_ms.saturating_add(MINUTE / 2) / MINUTE;
    let short = minutes.div_ceil(5).clamp(1, 15);
    let length = if completed > 0 && completed % 4 == 0 { (short * 3).clamp(15, 30) } else { short };
    length * MINUTE
}

#[no_mangle]
pub extern "C" fn cafe_read(session: &Session, now: u64) -> Snapshot {
    let elapsed = if session.active != 0 { now.saturating_sub(session.phase_start) } else { 0 };
    Snapshot { elapsed, target: session.target,
        study: session.study_ms + if session.is_rest == 0 { elapsed } else { 0 },
        rest: session.rest_ms + if session.is_rest != 0 { elapsed } else { 0 },
        completed: session.completed, is_rest: session.is_rest,
        due: u8::from(session.active != 0 && elapsed >= session.target) }
}

#[no_mangle]
pub extern "C" fn cafe_take_alert(session: &mut Session, now: u64) -> u8 {
    if session.alerted == 0 && cafe_read(session, now).due != 0 {
        session.alerted = 1;
        return 1;
    }
    0
}

#[no_mangle]
pub extern "C" fn cafe_confirm(session: &mut Session, now: u64) -> u8 {
    cafe_confirm_with_breaks(session, now, 0, 0)
}

#[no_mangle]
pub extern "C" fn cafe_planned_break(study_ms: u64, completed: u64, short: u32, long: u32) -> u64 {
    if short == 0 || long == 0 { return cafe_break_ms(study_ms, completed); }
    let minutes = if completed > 0 && completed % 4 == 0 { long } else { short };
    u64::from(minutes.min(120)) * MINUTE
}

#[no_mangle]
pub extern "C" fn cafe_confirm_with_breaks(session: &mut Session, now: u64, short: u32, long: u32) -> u8 {
    let snapshot = cafe_read(session, now);
    if snapshot.due == 0 { return 0; }
    session.study_ms = snapshot.study;
    session.rest_ms = snapshot.rest;
    if session.is_rest == 0 {
        session.completed += 1;
        session.target = cafe_planned_break(snapshot.elapsed, session.completed, short, long);
    } else {
        session.target = session.study_target;
    }
    session.is_rest ^= 1;
    session.alerted = 0;
    session.phase_start = now;
    1
}

#[no_mangle]
pub extern "C" fn cafe_stop(session: &mut Session, now: u64) -> Snapshot {
    let snapshot = cafe_read(session, now);
    session.study_ms = snapshot.study;
    session.rest_ms = snapshot.rest;
    session.active = 0;
    snapshot
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn click_latency_belongs_to_current_phase() {
        let mut s = cafe_start(25, 500);
        assert_eq!(cafe_confirm(&mut s, 50_000), 0);
        let due = 500 + 25 * MINUTE;
        assert_eq!(cafe_take_alert(&mut s, due-1), 0);
        assert_eq!(cafe_take_alert(&mut s, due), 1);
        assert_eq!(cafe_take_alert(&mut s, due + 8 * MINUTE), 0);
        let change = due + 10 * MINUTE;
        assert_eq!(cafe_confirm(&mut s, change), 1);
        assert_eq!(cafe_confirm(&mut s, change), 0);
        assert_eq!(s.target, 7 * MINUTE);
        assert_eq!(cafe_take_alert(&mut s, change + 7 * MINUTE), 1);
        assert_eq!(cafe_take_alert(&mut s, change + 9 * MINUTE), 0);
        assert_eq!(cafe_confirm(&mut s, change + 9 * MINUTE), 1);
        let end = cafe_stop(&mut s, change + 12 * MINUTE);
        assert_eq!((end.study, end.rest, end.completed), (38 * MINUTE, 9 * MINUTE, 1));
        assert_eq!(cafe_stop(&mut s, change + 14 * MINUTE).study, end.study);
    }
    #[test]
    fn short_and_long_break_cycle_repeats() {
        let mut s = cafe_start(25,0);
        let mut now = 0;
        for flow in 1..=8 {
            now += s.target;
            assert_eq!(cafe_confirm(&mut s, now), 1);
            assert_eq!(s.target, if flow % 4 == 0 {15} else {5} * MINUTE);
            now += s.target;
            assert_eq!(cafe_confirm(&mut s, now), 1);
        }
        assert_eq!(s.completed,8);
    }
    #[test]
    fn overdue_rest_is_counted_until_stop() {
        let mut s = cafe_start(1,100);
        cafe_confirm(&mut s,MINUTE+100);
        let end=cafe_stop(&mut s,4*MINUTE+100);
        assert_eq!((end.study,end.rest),(MINUTE,3*MINUTE));
        assert_eq!(cafe_take_alert(&mut s,u64::MAX),0);
        assert_eq!(cafe_confirm(&mut s,u64::MAX),0);
    }
    #[test]
    fn bounds_and_break_caps() {
        assert_eq!(cafe_start(0,0).target,MINUTE);
        assert_eq!(cafe_start(999,0).target,120*MINUTE);
        assert_eq!(cafe_break_ms(120*MINUTE,1),15*MINUTE);
        assert_eq!(cafe_break_ms(120*MINUTE,4),30*MINUTE);
    }
}
