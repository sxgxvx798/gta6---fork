//! Host-memory admission for speculative texture work and reusable upload storage.
//! Tuned for both 16 GB RAM (tight) and 32 GB RAM (limited) Windows hosts with large pagefiles.
use std::sync::OnceLock;
use std::sync::atomic::{AtomicBool, AtomicU64, Ordering};
use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};

const MIB: u64 = 1 << 20;
const GIB: u64 = 1 << 30;
static PRESSURED: AtomicBool = AtomicBool::new(false);
static HEADROOM: AtomicU64 = AtomicU64::new(u64::MAX);

fn memory_status() -> Option<MEMORYSTATUSEX> {
    // SAFETY: the API initializes the fields of a correctly sized structure.
    let mut status: MEMORYSTATUSEX = unsafe { std::mem::zeroed() };
    status.dwLength = std::mem::size_of::<MEMORYSTATUSEX>() as u32;
    (unsafe { GlobalMemoryStatusEx(&mut status) } != 0).then_some(status)
}

// The texture sweep may run for seconds inside a single submitted frame.
static NEXT_MEM_SAMPLE: AtomicU64 = AtomicU64::new(0);
static AVAILABLE_PHYS: AtomicU64 = AtomicU64::new(u64::MAX);
static AVAILABLE_COMMIT: AtomicU64 = AtomicU64::new(u64::MAX);
static RETRY_UPLOAD_AT: AtomicU64 = AtomicU64::new(0);

pub(crate) fn allocation_error(error: &windows::core::Error) {
    if error.code() == windows::Win32::Foundation::E_OUTOFMEMORY {
        crate::telemetry::OOM_ERRORS.fetch_add(1, Ordering::Relaxed);
        RETRY_UPLOAD_AT.fetch_max(crate::host::coarse_ms().saturating_add(500), Ordering::Relaxed);
    }
}

thread_local! {
    static STAGING_DEFERRED: std::cell::Cell<bool> = const { std::cell::Cell::new(false) };
}

pub(crate) fn note_staging_deferred() {
    STAGING_DEFERRED.set(true);
}

pub(crate) fn take_staging_deferred() -> bool {
    STAGING_DEFERRED.replace(false)
}

pub(crate) fn upload_refused() -> bool {
    crate::host::coarse_ms() < RETRY_UPLOAD_AT.load(Ordering::Relaxed)
}

fn sample_memory(now: u64) -> (u64, u64) {
    let next = NEXT_MEM_SAMPLE.load(Ordering::Relaxed);
    if now >= next
        && NEXT_MEM_SAMPLE
            .compare_exchange(next, now.saturating_add(32), Ordering::Relaxed, Ordering::Relaxed)
            .is_ok()
        && let Some(status) = memory_status()
    {
        AVAILABLE_PHYS.store(status.ullAvailPhys, Ordering::Relaxed);
        AVAILABLE_COMMIT.store(status.ullAvailPageFile, Ordering::Relaxed);
    }
    (AVAILABLE_PHYS.load(Ordering::Relaxed), AVAILABLE_COMMIT.load(Ordering::Relaxed))
}

fn has_upload_reserve(commit: u64, bake: bool) -> bool {
    // Keep a protective floor against Rust/game OOM aborts without starving
    // bindless world textures or one-shot ped decoration bakes when steady-state
    // commit headroom sits in the 1-4 GiB range on 32 GiB hosts.
    commit >= if bake { 256 * MIB } else { 512 * MIB }
}

fn has_growth_reserve(commit: u64, bake: bool) -> bool {
    // Growing a fresh 64 MiB upload block for speculative bindless prefetch
    // requires more headroom than reusing slices already committed inside the
    // staging pool.
    commit >= if bake { 256 * MIB } else { 1024 * MIB }
}

/// Leave commit headroom for game allocations and submissions already in flight
/// while never starving bindless textures when Windows 11 Memory Compression keeps
/// `ullAvailPhys` in the 200-600 MiB range with tens of GiB of free commit.
pub(crate) fn admit_texture_pass(bake: bool) -> bool {
    let now = crate::host::coarse_ms();
    if now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) {
        return false;
    }
    let (_, commit) = sample_memory(now);
    has_upload_reserve(commit, bake)
}

/// Whether the staging allocator may commit a brand-new OS upload buffer
/// (reusing existing free ranges in already-committed pool blocks stays open
/// whenever `admit_texture_pass` is true).
pub(crate) fn allow_staging_growth(bake: bool) -> bool {
    let now = crate::host::coarse_ms();
    if now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) {
        return false;
    }
    let (_, commit) = sample_memory(now);
    has_growth_reserve(commit, bake)
}

/// True on <= 32 GiB RAM hosts.
pub(crate) fn limited_host_ram() -> bool {
    static LIMITED: OnceLock<bool> = OnceLock::new();
    *LIMITED.get_or_init(|| memory_status().is_some_and(|s| s.ullTotalPhys <= 32 * GIB))
}

/// True on <= 20 GiB RAM hosts (i.e., 16 GB RAM laptops/desktops).
/// Opt-out via `VICTORY_LOW_RAM_MODE=0`, force-on via `VICTORY_LOW_RAM_MODE=1`.
pub(crate) fn tight_host_ram() -> bool {
    static TIGHT: OnceLock<bool> = OnceLock::new();
    *TIGHT.get_or_init(|| {
        if let Ok(v) = std::env::var("VICTORY_LOW_RAM_MODE") {
            match v.trim() {
                "0" => return false,
                "1" => return true,
                _ => {}
            }
        }
        memory_status().is_some_and(|s| s.ullTotalPhys <= 20 * GIB)
    })
}

#[cfg(test)]
fn next_pressure(was: bool, physical: u64, commit: u64) -> bool {
    next_pressure_for(was, physical, commit, false)
}

#[cfg(test)]
fn next_pressure_for(was: bool, physical: u64, commit: u64, tight: bool) -> bool {
    next_pressure_with_shared(was, physical, commit, [0, 0], tight)
}

/// `shared` = DXGI non-local [used, budget] (budget 0: not known, not looked at).
fn next_pressure_with_shared(was: bool, physical: u64, commit: u64, shared: [u64; 2], tight: bool) -> bool {
    if tight {
        // On 16 GB Windows 11 with Memory Compression ON, `ullAvailPhys` normally
        // sits at 200-600 MiB during open-world play while Standby/Compressed RAM
        // and the pagefile back 20+ GiB of free commit. Enter soft pressure when
        // commit <= 3 GiB, free physical <= 192 MiB, OR DXGI Shared GPU Memory
        // reaches 85 % of its budget; exit at commit >= 4.5 GiB, phys >= 384 MiB
        // and shared < 75 % of budget.
        // V5.10: V4.3's absolute shared rule (in at 4 GiB, out under 3.5 GiB)
        // held pressure from the first minute to the end of every V5 run: the
        // RTX 5060 laptop uses 3.9-5.1 GB of a 7.0 GB shared budget in steady
        // play (diag_v5_20261201-003151: 452 of 467 s pressured; that also
        // kept V5.9's compaction from ever moving a texture).
        let [used, budget] = shared;
        let shared_at = |percent: u64| budget != 0 && used >= budget / 100 * percent;
        if was {
            physical < 384 * MIB || commit < 4608 * MIB || shared_at(75)
        } else {
            physical <= 192 * MIB || commit <= 3 * GIB || shared_at(85)
        }
    } else if was {
        physical < 5 * GIB || commit < 6 * GIB
    } else {
        physical <= 3 * GIB || commit <= 4 * GIB
    }
}

/// Called by the once-per-second submission sweep. A failed sample keeps the last good state.
pub(crate) fn refresh() {
    let Some(status) = memory_status() else { return };
    let (physical, commit) = (status.ullAvailPhys, status.ullAvailPageFile);
    let shared = crate::host::host()
        .and_then(|h| h.video_memory())
        .map_or([0, 0], |m| [m[3], m[2]]);
    let shared_gpu = shared[0];
    AVAILABLE_PHYS.store(physical, Ordering::Relaxed);
    AVAILABLE_COMMIT.store(commit, Ordering::Relaxed);
    HEADROOM.store(physical.min(commit), Ordering::Relaxed);
    let was = pressured();
    let pressure = next_pressure_with_shared(was, physical, commit, shared, tight_host_ram());
    if pressure != was {
        PRESSURED.store(pressure, Ordering::Relaxed);
        if pressure {
            tracing::warn!(
                pid = std::process::id(),
                frame = crate::frame::current(),
                physical_free_mib = physical >> 20,
                available_commit_mib = commit >> 20,
                shared_gpu_mib = shared_gpu >> 20,
                tight_ram = tight_host_ram(),
                buffer_mirror_span_mib = crate::shadow::live_span_bytes() >> 20,
                texture_staging_mib = crate::texture::live_staging_bytes() >> 20,
                spare_scratch_mib = crate::host::ALIVE[4].load(Ordering::Relaxed) >> 20,
                game_filled_gpu_texture_mib = crate::resource::KINDS[1].load(Ordering::Relaxed) >> 20,
                "host memory pressure: limiting texture prefetch and idle upload storage"
            );
        } else {
            tracing::info!(
                physical_free_mib = physical >> 20,
                available_commit_mib = commit >> 20,
                shared_gpu_mib = shared_gpu >> 20,
                "host memory pressure cleared"
            );
        }
    }
}

pub(crate) fn headroom() -> Option<u64> {
    let bytes = HEADROOM.load(Ordering::Relaxed);
    (bytes != u64::MAX).then_some(bytes)
}

pub(crate) fn pressured() -> bool {
    PRESSURED.load(Ordering::Relaxed)
}

/// True when OS commit headroom is critically low (< 1.5 GiB) or an allocation
/// just failed with `E_OUTOFMEMORY`, requiring emergency throttling.
/// Never triggered solely by low `ullAvailPhys` when Windows Memory Compression
/// + pagefile still have gigabytes of commit available.
pub(crate) fn critical_commit() -> bool {
    let now = crate::host::coarse_ms();
    if now < RETRY_UPLOAD_AT.load(Ordering::Relaxed) {
        return true;
    }
    let (_, commit) = sample_memory(now);
    commit < 1536 * MIB
}

/// A soft per-frame admission limit. A single texture can cross it. The
/// queue retains unserved slots so they can be retried on later frames.
pub(crate) fn prefetch_limit(bytes: u64, pressure: bool, critical: bool, limited: bool, staging: u64) -> u64 {
    prefetch_limit_for(bytes, pressure, critical, limited, tight_host_ram(), staging)
}

fn prefetch_limit_for(bytes: u64, pressure: bool, critical: bool, limited: bool, tight: bool, staging: u64) -> u64 {
    if critical {
        bytes.min(16 << 20)
    } else if tight && (pressure || staging >= 256 * MIB) {
        bytes.min(32 << 20)
    } else if pressure || (limited && staging >= GIB) {
        bytes.min(64 << 20)
    } else {
        bytes
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn bake_and_lookahead_leave_room_for_live_game_allocations() {
        for (commit, bake, lookahead, growth) in [
            (128 * MIB, false, false, false),
            (256 * MIB, true, false, false),
            (512 * MIB, true, true, false),
            (768 * MIB, true, true, false),
            (1024 * MIB, true, true, true),
        ] {
            assert_eq!(has_upload_reserve(commit, true), bake);
            assert_eq!(has_upload_reserve(commit, false), lookahead);
            assert_eq!(has_growth_reserve(commit, false), growth);
        }
    }

    #[test]
    fn either_constraint_enters_pressure_and_both_must_recover() {
        assert!(next_pressure(false, 12 * GIB, 4 * GIB));
        assert!(next_pressure(false, 3 * GIB, 16 * GIB));
        assert!(next_pressure(true, 4 * GIB, 7 * GIB));
        assert!(next_pressure(true, 6 * GIB, 5 * GIB));
        assert!(!next_pressure(true, 5 * GIB, 6 * GIB));
        assert!(!next_pressure(false, 4 * GIB, 5 * GIB));
        // Tight 16 GB with Windows Memory Compression: 419 MiB phys + 20 GiB commit is NOT pressured;
        // <= 192 MiB phys enters; exits once >= 384 MiB phys and >= 4.5 GiB commit.
        assert!(!next_pressure_for(false, 419 * MIB, 20 * GIB, true));
        assert!(next_pressure_for(false, 180 * MIB, 20 * GIB, true));
        assert!(next_pressure_for(true, 300 * MIB, 20 * GIB, true));
        assert!(!next_pressure_for(true, 400 * MIB, 20 * GIB, true));
        // Shared GPU memory against its budget (7168 MiB on the 16 GB laptop):
        // steady play at 3.9-5.1 GB is no pressure; in at 85 %, out under 75 %.
        let budget = 7168 * MIB;
        assert!(!next_pressure_with_shared(false, 600 * MIB, 15 * GIB, [5100 * MIB, budget], true));
        assert!(next_pressure_with_shared(false, 600 * MIB, 15 * GIB, [6200 * MIB, budget], true));
        assert!(next_pressure_with_shared(true, 600 * MIB, 15 * GIB, [5500 * MIB, budget], true));
        assert!(!next_pressure_with_shared(true, 600 * MIB, 15 * GIB, [5300 * MIB, budget], true));
        assert!(!next_pressure_with_shared(false, 600 * MIB, 15 * GIB, [7000 * MIB, 0], true));
    }

    #[test]
    fn prefetch_respects_existing_budgets_and_resumes_after_recovery() {
        assert_eq!(prefetch_limit_for(512 << 20, false, false, true, false, GIB), 64 << 20);
        assert_eq!(prefetch_limit_for(512 << 20, false, false, true, false, GIB - 1), 512 << 20);
        assert_eq!(prefetch_limit_for(512 << 20, false, false, false, false, 2 * GIB), 512 << 20);
        assert_eq!(prefetch_limit_for(512 << 20, false, false, true, true, 256 * MIB), 32 << 20);
        assert_eq!(prefetch_limit_for(0, true, true, false, false, 0), 0);
        assert_eq!(prefetch_limit_for(8 << 20, true, true, false, false, 0), 8 << 20);
        assert_eq!(prefetch_limit_for(512 << 20, true, false, false, false, 0), 64 << 20);
        assert_eq!(prefetch_limit_for(512 << 20, true, true, false, false, 0), 16 << 20);
        assert_eq!(prefetch_limit_for(192 << 20, false, false, false, false, 0), 192 << 20);
    }
}
