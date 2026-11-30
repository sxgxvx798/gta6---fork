//! The floors the driver's shader compiles are held to, and what a refused
//! compile is told to its maker.
//!
//! It sits beside the pressure switch of `crate::residency`, which it does not
//! replace: that switch limits optional work (texture prefetch, idle upload
//! storage) from the same system figures; this is the admission of one thing
//! that cannot be undone half way, a compile inside the driver.
//!
//! Why: the card's shader compiler runs inside our process and takes
//! gigabytes for a big program. Where it finds no memory it ends the process
//! (`ptxas fatal: Memory allocation failure`), and an allocation that fails
//! in a driver library cannot be caught, so it has to be kept from
//! happening: before the driver is asked to compile, the commit the PC can
//! still promise is looked at (`crate::compilemem`).
//!
//! Commit is the hard limit: when it is exhausted allocations fail for the
//! whole process (`VICTORY_COMMIT_FLOOR_MB`, default 4096: commit that must
//! remain; `0` turns that check off). Free physical memory is not: Windows
//! trims working sets and pages to the pagefile, and the title itself commits
//! some 17 GB, so on a 31 GB PC what is free sits near 3 GB in every run. It
//! is a soft throttle (`VICTORY_MEMORY_FLOOR_MB`, default 1024; `0` off):
//! under it nothing is refused for that alone, compiles are let start one at
//! a time. A floor of 3072 refused 4,182 compiles in one run.
//!
//! The commit left is counted as `crate::residency` counts it: the limit of
//! the moment plus what the pagefiles may still grow by
//! (`residency::available_commit`, `VICTORY_COMMIT_GROWTH=0` for the limit
//! alone). Counted from the limit of the moment alone (`ullAvailPageFile`),
//! a system-managed pagefile kept the guard at its floor through the whole
//! world load: 1,325 to 1,354 compiles put off in each of three runs (RTX
//! 5080, 32 GB, Series X, 1440p and 4K), the draws of those pipelines dropped
//! and the game at 0.1 to 0.2 fps, with 3.9 GB left under the limit of the
//! moment while the residency pass saw 83 GB that could still be committed.
//!
//! shortcut: the figures are the system's, read when asked, with no
//! reservation: two threads that ask together can both be let through. The
//! floors are large against any one compile, which covers that.

use std::sync::atomic::{AtomicU64, Ordering};

const PHYSICAL_FLOOR_MB: u64 = 1024;
const COMMIT_FLOOR_MB: u64 = 4096;

/// What the system says is free.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Figures {
    /// The PC's physical memory.
    pub(crate) physical: u64,
    /// Physical memory available now.
    pub(crate) free_physical: u64,
    /// Commit that can still be promised: the commit limit less the commit,
    /// plus what the pagefiles may still grow by.
    pub(crate) free_commit: u64,
}

/// What must remain free after a compile starts (0: not checked).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Floors {
    pub(crate) physical: u64,
    pub(crate) commit: u64,
}

/// The answer for one compile.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Verdict {
    Allow,
    /// Free physical memory would fall under its (soft) floor: nothing is
    /// refused for that alone ([`Verdict::refuses`]).
    Throttle,
    /// The commit left would fall under its floor.
    Commit,
}

impl Verdict {
    /// Whether the compile is turned down: only for commit.
    pub(crate) fn refuses(self) -> bool {
        self == Verdict::Commit
    }

    fn text(self) -> &'static str {
        match self {
            Verdict::Allow => "allowed",
            Verdict::Throttle => "free physical memory would fall under its soft floor",
            Verdict::Commit => "the commit left would fall under its floor",
        }
    }
}

/// The floors the switches name; a value that is not a number is the default.
pub(crate) fn floors_of(physical_mb: Option<&str>, commit_mb: Option<&str>) -> Floors {
    let mb = |v: Option<&str>, default: u64| {
        v.and_then(|v| v.trim().parse::<u64>().ok()).unwrap_or(default).saturating_mul(1 << 20)
    };
    Floors { physical: mb(physical_mb, PHYSICAL_FLOOR_MB), commit: mb(commit_mb, COMMIT_FLOOR_MB) }
}

/// Whether `size` more bytes may be taken. Unknown figures (the call failed)
/// let it through: nothing is known to be wrong.
pub(crate) fn decide(size: u64, figures: Option<Figures>, floors: Floors) -> Verdict {
    decide_with(size, figures, floors, crate::residency::low_ram_mode())
}

/// Free physical memory under which a compile is still throttled with
/// `VICTORY_LOW_RAM_MODE=1`, whatever the commit: the PC's memory really
/// running out (the same figure `crate::residency` enters pressure at).
const LOW_RAM_PHYSICAL_MB: u64 = 192;

/// [`decide`] with the low-memory mode a parameter, so a test can replay it.
///
/// `VICTORY_LOW_RAM_MODE=1` (RTX 5060 low-memory fork, B.5): on a 16 GB
/// laptop with Windows' memory compression the free physical memory sits at
/// 200 MB to 1.3 GB through the whole open world while 12 to 35 GB can still
/// be committed (V5B runs 20261201-011546 and -012806: `free_physical_mb=1249`
/// with `free_commit_mb=34983`). The soft floor of 1 GiB then throttled
/// every compile to one at a time and put off those of the title's own
/// threads after a second (`compilemem::begin`), for memory Windows gives
/// back by compressing and trimming. There free physical memory throttles
/// only when it is really gone ([`LOW_RAM_PHYSICAL_MB`]) or when the commit
/// is near its floor too (under twice the floor); the commit floor itself
/// is unchanged and still refuses.
fn decide_with(size: u64, figures: Option<Figures>, floors: Floors, low_ram: bool) -> Verdict {
    let Some(f) = figures else {
        return Verdict::Allow;
    };
    let free_commit = f.free_commit.saturating_sub(size);
    if floors.commit > 0 && free_commit < floors.commit {
        return Verdict::Commit;
    }
    let free_physical = f.free_physical.saturating_sub(size);
    if floors.physical > 0 && free_physical < floors.physical {
        if !low_ram {
            return Verdict::Throttle;
        }
        let gone = free_physical < (LOW_RAM_PHYSICAL_MB << 20).min(floors.physical);
        let commit_near = floors.commit > 0 && free_commit < floors.commit.saturating_mul(2);
        if gone || commit_near {
            return Verdict::Throttle;
        }
    }
    Verdict::Allow
}

/// The system's figures now (`crate::residency`'s own query).
pub(crate) fn figures_now() -> Option<Figures> {
    let m = crate::residency::memory_status()?;
    Some(Figures { physical: m.ullTotalPhys, free_physical: m.ullAvailPhys, free_commit: crate::residency::available_commit(&m) })
}

/// The floors of this run.
pub(crate) fn floors() -> Floors {
    static FLOORS: std::sync::OnceLock<Floors> = std::sync::OnceLock::new();
    *FLOORS.get_or_init(|| {
        let floors = floors_of(
            std::env::var("VICTORY_MEMORY_FLOOR_MB").ok().as_deref(),
            std::env::var("VICTORY_COMMIT_FLOOR_MB").ok().as_deref(),
        );
        tracing::info!(
            physical_mb = floors.physical >> 20,
            commit_mb = floors.commit >> 20,
            "memory guard: a driver compile starts one at a time while free physical memory is under the first floor, and is put off while it would leave commit under the second (VICTORY_MEMORY_FLOOR_MB, VICTORY_COMMIT_FLOOR_MB; 0 turns a check off)"
        );
        if crate::residency::low_ram_mode() {
            tracing::info!(
                physical_mb = LOW_RAM_PHYSICAL_MB.min(floors.physical >> 20),
                commit_near_mb = floors.commit.saturating_mul(2) >> 20,
                "memory guard (VICTORY_LOW_RAM_MODE=1): under the first floor compiles are held to one at a time only while free physical memory is under this much or commit is under twice its floor"
            );
        }
        floors
    })
}

/// Compiles refused (put off), since the start.
static REFUSED: AtomicU64 = AtomicU64::new(0);

thread_local! {
    /// Set when a compile on this thread was refused for the PC's memory
    /// ([`take_deferred`]).
    static DEFERRED: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

/// A compile the gate (`crate::compilemem`) did not let start: counted, said
/// in the log (the first, and every power of two after), and told to the
/// pipeline's maker, which makes the pipeline again later.
pub(crate) fn refuse_compile(what: &str, verdict: Verdict, figures: Option<Figures>) {
    let n = REFUSED.fetch_add(1, Ordering::Relaxed) + 1;
    if n == 1 || n.is_power_of_two() {
        tracing::warn!(
            what,
            so_far = n,
            free_physical_mb = figures.map_or(0, |f| f.free_physical >> 20),
            free_commit_mb = figures.map_or(0, |f| f.free_commit >> 20),
            reason = verdict.text(),
            "memory guard: a compile is put off (it is made again later; the process goes on)"
        );
    }
    DEFERRED.set(true);
}

/// Whether a compile on this thread was refused by the guard since the last
/// call. A pipeline whose compile was refused so is not refused for good: it
/// is made again later (`pipeline::make`).
pub(crate) fn take_deferred() -> bool {
    DEFERRED.replace(false)
}

/// Whether a compile on this thread was refused since [`take_deferred`]
/// (looked at, not taken).
pub(crate) fn deferred() -> bool {
    DEFERRED.get()
}

/// The error a refused compile gives: what the driver itself gives when it
/// finds no memory.
pub(crate) fn refusal() -> windows::core::Error {
    windows::core::Error::from(windows::Win32::Foundation::E_OUTOFMEMORY)
}

#[cfg(test)]
mod tests {
    use super::{Figures, Floors, Verdict, decide_with, floors_of};

    fn decide(size: u64, figures: Option<Figures>, floors: Floors) -> Verdict {
        decide_with(size, figures, floors, false)
    }

    const MB: u64 = 1 << 20;
    const GB: u64 = 1 << 30;

    fn figures(free_physical: u64, free_commit: u64) -> Option<Figures> {
        Some(Figures { physical: 31 * GB, free_physical, free_commit })
    }

    fn floors() -> Floors {
        floors_of(None, None)
    }

    #[test]
    fn the_defaults_are_one_gb_of_memory_and_four_of_commit() {
        assert_eq!(floors(), Floors { physical: GB, commit: 4 * GB });
        assert_eq!(floors_of(Some(" 1024 "), Some("0")), Floors { physical: GB, commit: 0 });
        assert_eq!(floors_of(Some("many"), Some("")), floors(), "what is not a number is the default");
    }

    #[test]
    fn plenty_of_room_lets_a_compile_through() {
        assert_eq!(decide(GB, figures(20 * GB, 40 * GB), floors()), Verdict::Allow);
        // Just on the floors: what remains is the floor, which is allowed.
        assert_eq!(decide(GB, figures(2 * GB, 5 * GB), floors()), Verdict::Allow);
    }

    #[test]
    fn free_memory_under_its_floor_throttles_and_refuses_nothing() {
        assert_eq!(decide(0, figures(GB - 1, 40 * GB), floors()), Verdict::Throttle);
        assert_eq!(decide(64 * MB, figures(GB + 63 * MB, 40 * GB), floors()), Verdict::Throttle);
        assert_eq!(decide(64 * MB, figures(GB + 64 * MB, 40 * GB), floors()), Verdict::Allow);
        // More than is free: throttled, not wrapped around, and not refused.
        let v = decide(40 * GB, figures(2 * GB, 400 * GB), floors());
        assert_eq!(v, Verdict::Throttle);
        assert!(!v.refuses());
        // Commit comes first: with both short the answer is the hard one.
        assert_eq!(decide(0, figures(0, 0), floors()), Verdict::Commit);
        assert!(Verdict::Commit.refuses() && !Verdict::Allow.refuses());
    }

    #[test]
    fn commit_under_its_floor_refuses_even_with_free_memory() {
        assert_eq!(decide(0, figures(20 * GB, 4 * GB - 1), floors()), Verdict::Commit);
        assert_eq!(decide(GB, figures(20 * GB, 4 * GB + GB - 1), floors()), Verdict::Commit);
        assert_eq!(decide(GB, figures(20 * GB, 5 * GB), floors()), Verdict::Allow);
    }

    #[test]
    fn a_floor_of_zero_is_not_checked_and_unknown_figures_let_it_through() {
        let off = floors_of(Some("0"), Some("0"));
        assert_eq!(decide(40 * GB, figures(0, 0), off), Verdict::Allow);
        assert_eq!(decide(40 * GB, None, floors()), Verdict::Allow);
        let commit_only = floors_of(Some("0"), None);
        assert_eq!(decide(0, figures(0, 40 * GB), commit_only), Verdict::Allow);
        assert_eq!(decide(0, figures(40 * GB, 0), commit_only), Verdict::Commit);
    }

    #[test]
    fn low_ram_mode_does_not_throttle_for_compressed_memory_while_commit_is_left() {
        let low = |size, free_physical, free_commit| decide_with(size, figures(free_physical, free_commit), floors(), true);
        // The V5B log: 1,249 MB free, 34,983 MB of commit left.
        assert_eq!(decide(0, figures(1249 * MB, 34_983 * MB), floors()), Verdict::Allow);
        assert_eq!(decide(64 * MB, figures(1000 * MB, 34_983 * MB), floors()), Verdict::Throttle, "the base throttles");
        assert_eq!(low(64 * MB, 1000 * MB, 34_983 * MB), Verdict::Allow);
        assert_eq!(low(0, 300 * MB, 12 * GB), Verdict::Allow, "200-600 MB free with commit left");
        // Really out of memory: throttled as before, not refused.
        assert_eq!(low(0, 191 * MB, 30 * GB), Verdict::Throttle);
        assert_eq!(low(64 * MB, 250 * MB, 30 * GB), Verdict::Throttle);
        // Commit near its floor (under twice it) with little free: throttled.
        assert_eq!(low(0, 900 * MB, 8 * GB - 1), Verdict::Throttle);
        assert_eq!(low(0, 900 * MB, 8 * GB), Verdict::Allow);
        // The commit floor still refuses, and over the soft floor nothing changes.
        assert_eq!(low(0, 20 * GB, 4 * GB - 1), Verdict::Commit);
        assert_eq!(low(0, 2 * GB, 40 * GB), Verdict::Allow);
        // Floors set to 0 stay off.
        assert_eq!(decide_with(0, figures(0, 40 * GB), floors_of(Some("0"), None), true), Verdict::Allow);
        // A soft floor set under 192 MB is that floor.
        let small = floors_of(Some("100"), None);
        assert_eq!(decide_with(0, figures(150 * MB, 40 * GB), small, true), Verdict::Allow);
        assert_eq!(decide_with(0, figures(99 * MB, 40 * GB), small, true), Verdict::Throttle);
    }

    #[test]
    fn a_compile_refused_for_memory_is_told_to_its_maker_once() {
        super::take_deferred();
        assert!(!super::deferred());
        super::refuse_compile("a test", Verdict::Commit, figures(GB, 2 * GB));
        assert!(super::deferred(), "looking does not take it");
        assert!(super::take_deferred(), "refused: told");
        assert!(!super::take_deferred(), "and taken");
    }
}