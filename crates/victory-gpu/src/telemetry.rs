//! Per-second memory, VRAM, and frame-pacing telemetry for 16 GB RAM / 8 GB VRAM tuning.
//!
//! Zero per-frame hot-path cost: sampled once per second from `Meter::frame`.
//! When `VICTORY_TELEMETRY_CSV=<path>` is set, appends a structured CSV row every second
//! separating real rendered FPS, displayed FPS (with FG), frametime percentiles,
//! Windows process/system memory counters, DXGI local/non-local usage & budget,
//! and VIctory's own per-subsystem allocations.

use std::fs::{File, OpenOptions};
use std::io::{BufWriter, Write};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::Instant;

use windows_sys::Win32::System::ProcessStatus::{K32GetProcessMemoryInfo, PROCESS_MEMORY_COUNTERS_EX};
use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};
use windows_sys::Win32::System::Threading::GetCurrentProcess;

const MIB: u64 = 1 << 20;

/// Cumulative counters incremented by memory/residency/Streamline paths.
pub(crate) static OOM_ERRORS: AtomicU64 = AtomicU64::new(0);
pub(crate) static RECLAIMS: AtomicU64 = AtomicU64::new(0);
pub(crate) static RECLAIM_RETRIES_OK: AtomicU64 = AtomicU64::new(0);
pub(crate) static SL_VRAM_WARNS: AtomicU64 = AtomicU64::new(0);

/// Frame-time summary over one 1-second meter window.
#[derive(Clone, Copy, Default)]
pub(crate) struct FrameWindow {
    pub(crate) frames: u32,
    pub(crate) rendered_fps: f64,
    pub(crate) avg_ms: f64,
    pub(crate) median_ms: f32,
    pub(crate) p95_ms: f32,
    pub(crate) p99_ms: f32,
    pub(crate) max_ms: f32,
    pub(crate) over_50ms: usize,
    pub(crate) over_100ms: usize,
    pub(crate) cpu_submit_ms: f64,
    pub(crate) gpu_wait_ms: f64,
    pub(crate) copy_ms: f64,
    pub(crate) copy_mb: f64,
    pub(crate) tex_ms: f64,
    pub(crate) tex_mb: f64,
    pub(crate) readback_ms: f64,
    pub(crate) readback_mb: f64,
    pub(crate) dropped_draws: f64,
}

struct CsvState {
    started: Instant,
    writer: BufWriter<File>,
}

static CSV: OnceLock<Option<Mutex<CsvState>>> = OnceLock::new();

const HEADER: &str = "elapsed_s,frames,rendered_fps,fg_mult,displayed_fps,avg_ms,median_ms,p95_ms,p99_ms,max_ms,\
over_50ms,over_100ms,cpu_submit_ms,gpu_wait_ms,copy_ms,copy_mb,tex_ms,tex_mb,readback_ms,readback_mb,dropped_draws,\
proc_private_mb,proc_ws_mb,proc_peak_ws_mb,page_faults_s,sys_phys_avail_mb,sys_commit_used_mb,sys_commit_limit_mb,sys_commit_avail_mb,\
dxgi_vram_used_mb,dxgi_vram_budget_mb,dxgi_shared_used_mb,dxgi_shared_budget_mb,\
vic_tex_filled_mb,vic_tex_tiles_mb,vic_targets_mb,vic_tex_pool_blocks_mb,vic_tex_pool_free_mb,vic_stage_pool_blocks_mb,\
vic_shadow_card_mb,vic_tex_staging_mb,vic_spare_scratch_mb,\
oom_errors,reclaims,reclaim_retries_ok,sl_vram_warns,pressured,\
null_slot_clips,max_title_slot,neutral_standins,tex_evicted,tex_returned,tex_let_go_again,tex_reuploaded,tex_wait_no_room,tex_wait_no_place,\
pool_drain_chosen,pool_drain_emptied,pool_drain_given_up,pool_moved,pool_moved_mb,pool_live_tracked,pool_move_slots,pool_moves_broken\n";

fn csv() -> Option<&'static Mutex<CsvState>> {
    CSV.get_or_init(|| {
        let path = std::env::var("VICTORY_TELEMETRY_CSV").ok()?;
        let path = path.trim();
        if path.is_empty() || path == "0" {
            return None;
        }
        if let Some(parent) = std::path::Path::new(path).parent()
            && !parent.as_os_str().is_empty()
        {
            let _ = std::fs::create_dir_all(parent);
        }
        let file = match OpenOptions::new().create(true).write(true).truncate(true).open(path) {
            Ok(f) => f,
            Err(e) => {
                tracing::warn!(path, error = %e, "telemetry: could not open VICTORY_TELEMETRY_CSV");
                return None;
            }
        };
        let mut writer = BufWriter::new(file);
        let _ = writer.write_all(HEADER.as_bytes());
        let _ = writer.flush();
        tracing::info!(path, "telemetry: writing per-second CSV (VICTORY_TELEMETRY_CSV)");
        Some(Mutex::new(CsvState { started: Instant::now(), writer }))
    })
    .as_ref()
}

/// Process and system memory snapshot in MiB.
#[derive(Clone, Copy, Default)]
pub(crate) struct HostMemSnapshot {
    pub(crate) proc_private_mb: u64,
    pub(crate) proc_ws_mb: u64,
    pub(crate) proc_peak_ws_mb: u64,
    pub(crate) page_fault_count: u64,
    pub(crate) sys_phys_avail_mb: u64,
    pub(crate) sys_commit_used_mb: u64,
    pub(crate) sys_commit_limit_mb: u64,
    pub(crate) sys_commit_avail_mb: u64,
}

pub(crate) fn snapshot_host_memory() -> HostMemSnapshot {
    let mut out = HostMemSnapshot::default();
    // SAFETY: zero-initialized Win32 output structs with cb / dwLength set.
    unsafe {
        let mut pmc: PROCESS_MEMORY_COUNTERS_EX = std::mem::zeroed();
        pmc.cb = std::mem::size_of::<PROCESS_MEMORY_COUNTERS_EX>() as u32;
        if K32GetProcessMemoryInfo(
            GetCurrentProcess(),
            (&raw mut pmc).cast(),
            std::mem::size_of::<PROCESS_MEMORY_COUNTERS_EX>() as u32,
        ) != 0
        {
            out.proc_private_mb = pmc.PrivateUsage as u64 / MIB;
            out.proc_ws_mb = pmc.WorkingSetSize as u64 / MIB;
            out.proc_peak_ws_mb = pmc.PeakWorkingSetSize as u64 / MIB;
            out.page_fault_count = u64::from(pmc.PageFaultCount);
        }
        let mut ms: MEMORYSTATUSEX = std::mem::zeroed();
        ms.dwLength = std::mem::size_of::<MEMORYSTATUSEX>() as u32;
        if GlobalMemoryStatusEx(&mut ms) != 0 {
            out.sys_phys_avail_mb = ms.ullAvailPhys / MIB;
            out.sys_commit_limit_mb = ms.ullTotalPageFile / MIB;
            out.sys_commit_avail_mb = ms.ullAvailPageFile / MIB;
            out.sys_commit_used_mb = ms.ullTotalPageFile.saturating_sub(ms.ullAvailPageFile) / MIB;
        }
    }
    out
}

/// Called once per second by `Meter::frame`.
pub(crate) fn record(w: FrameWindow) {
    let fg_mult = crate::streamline::shown_per_frame().max(1);
    let displayed_fps = w.rendered_fps * f64::from(fg_mult);

    let Some(csv_mutex) = csv() else {
        return;
    };

    let mem = snapshot_host_memory();
    static PREV_FAULTS: AtomicU64 = AtomicU64::new(0);
    let prev_faults = PREV_FAULTS.swap(mem.page_fault_count, Ordering::Relaxed);
    let page_faults_s = if prev_faults == 0 { 0 } else { mem.page_fault_count.saturating_sub(prev_faults) };
    let [vram_budget_mb, vram_used_mb, shared_budget_mb, shared_used_mb] =
        crate::host::host().and_then(|h| h.video_memory()).map_or([0; 4], |m| m.map(|b| b / MIB));

    let tex_filled = crate::resource::KINDS[1].load(Ordering::Relaxed);
    let tex_tiles = crate::tiles::given_total();
    let targets = crate::resource::HOST_TEXTURES[1].load(Ordering::Relaxed).saturating_sub(tex_filled);
    let [tex_pool_blocks_mb, stage_pool_blocks_mb] = crate::pool::memory();
    let tex_pool_free_mb = crate::pool::texture_room() / MIB;
    let shadow_card_mb = crate::shadow::live_span_bytes() / MIB;
    let tex_staging_mb = crate::texture::live_staging_bytes() / MIB;
    let spare_scratch_mb = crate::host::ALIVE[4].load(Ordering::Relaxed) / MIB;

    let oom = OOM_ERRORS.load(Ordering::Relaxed);
    let reclaims = RECLAIMS.load(Ordering::Relaxed);
    let retries_ok = RECLAIM_RETRIES_OK.load(Ordering::Relaxed);
    let sl_warns = SL_VRAM_WARNS.load(Ordering::Relaxed);
    let pressured = u8::from(crate::residency::pressured());

    let null_slot_clips = crate::descriptor::host::NULL_SLOT_CLIPS.load(Ordering::Relaxed);
    let max_title_slot = crate::descriptor::host::MAX_TITLE_SLOT.load(Ordering::Relaxed);
    let neutral_standins = crate::descriptor::host::LATE[3].load(Ordering::Relaxed);
    let tex_evicted = crate::resource::KINDS[2].load(Ordering::Relaxed);
    let tex_returned = crate::resource::KINDS[4].load(Ordering::Relaxed);
    let tex_let_go_again = crate::resource::LET_GO_AGAIN[0].load(Ordering::Relaxed);
    let tex_reuploaded = crate::draw::HEAP_TEXTURES_CHANGED.load(Ordering::Relaxed);
    let tex_wait_no_room = crate::draw::HEAP_TEXTURES_FULL.load(Ordering::Relaxed);
    let tex_wait_no_place = crate::draw::HEAP_TEXTURES_NO_PLACE[0].load(Ordering::Relaxed);
    // V5.5: whether pool drain/compaction really moves textures (V5.3/V5.4 never did).
    let [pool_drain_chosen, pool_drain_emptied, pool_drain_given_up, pool_moved, pool_moved_bytes, pool_live_tracked, pool_move_slots, pool_moves_broken] =
        crate::pool::drain_counts();

    if w.over_100ms > 0 {
        static STALL_LOGS: AtomicU64 = AtomicU64::new(0);
        let n = STALL_LOGS.fetch_add(1, Ordering::Relaxed) + 1;
        if n <= 10 || n.is_multiple_of(15) {
            // Note: `page_faults_s` from PROCESS_MEMORY_COUNTERS_EX counts BOTH
            // soft faults (write-watch / guard faults) and hard faults; check
            // measured CPU/GPU stages first so normal guard-fault traffic is
            // not misattributed as disk paging.
            let cause = if w.gpu_wait_ms >= 20.0 {
                "gpu_fence_wait"
            } else if w.copy_ms >= 20.0 {
                "buffer_copy"
            } else if w.cpu_submit_ms >= 30.0 {
                "cpu_submit"
            } else if w.tex_ms >= 15.0 {
                "texture_upload"
            } else if w.readback_ms >= 15.0 {
                "gpu_readback"
            } else if page_faults_s >= 100_000 {
                "page_fault_storm_soft_or_hard"
            } else {
                "title_or_streamline"
            };
            tracing::warn!(
                stall_window = n,
                cause,
                max_ms = w.max_ms,
                over_50ms = w.over_50ms,
                over_100ms = w.over_100ms,
                cpu_submit_ms = w.cpu_submit_ms,
                gpu_wait_ms = w.gpu_wait_ms,
                copy_ms = w.copy_ms,
                tex_ms = w.tex_ms,
                readback_ms = w.readback_ms,
                page_faults_s,
                phys_avail_mb = mem.sys_phys_avail_mb,
                vram_used_mb,
                reclaims,
                "frame stall (>100ms) breakdown"
            );
        }
    }

    let mut state = csv_mutex.lock().unwrap_or_else(|e| e.into_inner());
    let elapsed = state.started.elapsed().as_secs_f64();
    let _ = writeln!(
        state.writer,
        "{elapsed:.2},{},{:.2},{},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{},{},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{}",
        w.frames,
        w.rendered_fps,
        fg_mult,
        displayed_fps,
        w.avg_ms,
        w.median_ms,
        w.p95_ms,
        w.p99_ms,
        w.max_ms,
        w.over_50ms,
        w.over_100ms,
        w.cpu_submit_ms,
        w.gpu_wait_ms,
        w.copy_ms,
        w.copy_mb,
        w.tex_ms,
        w.tex_mb,
        w.readback_ms,
        w.readback_mb,
        w.dropped_draws,
        mem.proc_private_mb,
        mem.proc_ws_mb,
        mem.proc_peak_ws_mb,
        page_faults_s,
        mem.sys_phys_avail_mb,
        mem.sys_commit_used_mb,
        mem.sys_commit_limit_mb,
        mem.sys_commit_avail_mb,
        vram_used_mb,
        vram_budget_mb,
        shared_used_mb,
        shared_budget_mb,
        tex_filled / MIB,
        tex_tiles / MIB,
        targets / MIB,
        tex_pool_blocks_mb,
        tex_pool_free_mb,
        stage_pool_blocks_mb,
        shadow_card_mb,
        tex_staging_mb,
        spare_scratch_mb,
        oom,
        reclaims,
        retries_ok,
        sl_warns,
        pressured,
        null_slot_clips,
        max_title_slot,
        neutral_standins,
        tex_evicted,
        tex_returned,
        tex_let_go_again,
        tex_reuploaded,
        tex_wait_no_room,
        tex_wait_no_place,
        pool_drain_chosen,
        pool_drain_emptied,
        pool_drain_given_up,
        pool_moved,
        pool_moved_bytes / MIB,
        pool_live_tracked,
        pool_move_slots,
        pool_moves_broken,
    );
    let _ = state.writer.flush();
}
