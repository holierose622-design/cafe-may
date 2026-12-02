#include <stdint.h>
typedef struct {
    uint64_t phase_start, study_ms, rest_ms, target, study_target, completed;
    uint8_t is_rest, alerted, active;
} CafeSession;
typedef struct {
    uint64_t elapsed, target, study, rest, completed;
    uint8_t is_rest, due;
} CafeSnapshot;
CafeSession cafe_start(uint32_t minutes, uint64_t now);
uint64_t cafe_break_ms(uint64_t study_ms, uint64_t completed);
CafeSnapshot cafe_read(const CafeSession *session, uint64_t now);
uint8_t cafe_take_alert(CafeSession *session, uint64_t now);
uint8_t cafe_confirm(CafeSession *session, uint64_t now);
CafeSnapshot cafe_stop(CafeSession *session, uint64_t now);

uint64_t cafe_planned_break(uint64_t study_ms, uint64_t completed, uint32_t short_minutes, uint32_t long_minutes);
uint8_t cafe_confirm_with_breaks(CafeSession *session, uint64_t now, uint32_t short_minutes, uint32_t long_minutes);
