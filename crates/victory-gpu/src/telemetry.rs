//! Per-second memory, VRAM and frame-pacing CSV (`VICTORY_TELEMETRY_CSV=<path>`),
//! for comparing builds on a 16 GB RAM / 8 GB VRAM laptop.
//!
//! Brought over from the RTX 5060 low-memory fork (05078ecd, f2f3c788, V5.5)
//! with the same header and column order, so its runs of V2-V5 and this base
//! read with the same tools (`rtx5060/tools/analyze_telemetry.ps1`). One row a
//! second, from the frame meter (`host.rs`, `Meter::frame`); nothing is done
//! per frame, and nothing at all without the switch.
//!
//! Columns this base has no counter for are left empty, never 0: the pool's
//! drain and compaction (not in this base), the fork's reclaim/retry and
//! Streamline out-of-VRAM counters, `tex_let_go_again`, `tex_reuploaded` and
//! `tex_wait_no_place`. `neutral_standins` counts here what this base counts
//! (slots given the gray stand-in, `NEUTRAL_KINDS`), not the fork's per-draw
//! figure: compare it between runs of this base only. Three columns are
//! added at the end: `b_gone_neutral`, `b_low_ram_mode`, `b_xmem_title`;
//! B.6/B.7 add the memory breakdown after them, and B.8 the waits of the
//! submitting threads for landings (`b_settles` .. `b_relay_idle_ms`, the
//! figures of the log's "submissions sent ahead" lines) and the small fills
//! of `VICTORY_FILL_TITLE` (`b_fill_title_asked`, `b_fill_title_passed`).
//! B.9 adds where textures are let go from and what comes back
//! (`b_evict_*`, `b_slot_sampled_kept`), the widest free range of the
//! texture blocks, the system-memory copies by why they have no card side
//! (`b_sys_*`), and why title memory was not put in place (`b_direct_*`,
//! `b_noopen_*`, MB since the start). B.10 adds what the idle sweep's card
//! rule let go (`b_evict_sweep`, `b_evict_sweep_mb`, since the start) and the
//! windows of title memory outside buffers alive (`b_windows_n`,
//! `b_windows_mb`, `b_windows_asked_mb`) with those a longer one took the
//! place of (`b_windows_grown`, `VICTORY_WINDOW_GROW=1`). B.11 adds the texture line
//! (`b_room_line_mb`), what the idle sweep kept as held lately, the capped card rule's counts
//! (`b_card_*`), slots rewritten with a texture of another size and those that kept what they
//! showed (`b_rewrite_*`, `b_checked_neutral`), and slots growing windows made again
//! (`b_grow_*`), counts since the start.

use std::fs::{File, OpenOptions};
use std::io::{BufWriter, Write};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::{Mutex, OnceLock};
use std::time::Instant;

use windows_sys::Win32::System::ProcessStatus::{K32GetProcessMemoryInfo, PROCESS_MEMORY_COUNTERS_EX};
use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};
use windows_sys::Win32::System::Threading::GetCurrentProcess;

const MIB: u64 = 1 << 20;

/// Allocations refused with `E_OUTOFMEMORY` (`crate::residency::allocation_error`).
pub(crate) static OOM_ERRORS: AtomicU64 = AtomicU64::new(0);

/// One meter window (about a second) of presents.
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
    /// B.8: `crate::host::settle_waits`, per frame.
    pub(crate) waits: [f64; 10],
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
pool_drain_chosen,pool_drain_emptied,pool_drain_given_up,pool_moved,pool_moved_mb,pool_live_tracked,pool_move_slots,pool_moves_broken,\
b_gone_neutral,b_low_ram_mode,b_xmem_title,\
b_card_copies_mb,b_windows_card_mb,b_arena_card_mb,b_windows_mapped_mb,b_mirror_private_mb,b_mirror_file_mb,\
b_sysmem_copies_mb,b_upload_chunks_mb,b_upload_other_mb,b_title_pages_mb,b_title_committed_mb,\
b_pipelines_made,b_pipelines_loaded,b_returned_kept,b_direct_mb,\
b_settles,b_settle_wait_ms,b_wait_sync_ms,b_wait_read_ms,b_wait_read_fill_ms,b_wait_read_copy_ms,b_wait_read_texture_ms,\
b_wait_most_ms,b_relay_fetch_ms,b_relay_idle_ms,b_fill_title_asked,b_fill_title_passed,\
b_evict_slot,b_evict_streamed,b_evict_slot_back,b_evict_slot_back_fast,b_slot_sampled_kept,b_pool_widest_free_mb,\
b_sys_budget_mb,b_sys_cap_mb,b_sys_not_eligible_mb,b_sys_view_copy_mb,b_sys_other_mb,\
b_direct_not_open_mb,b_direct_cap_mb,b_direct_host_mb,\
b_noopen_view_run_mb,b_noopen_unmapped_mb,b_noopen_scattered_mb,b_noopen_holes_mb,\
b_evict_sweep,b_evict_sweep_mb,b_windows_n,b_windows_mb,b_windows_asked_mb,b_windows_grown,\
b_room_line_mb,b_sweep_held_kept,b_card_let_go,b_card_back_10s,b_card_paused,b_card_unreachable,b_card_protected,\
b_rewrite_sized,b_rewrite_kept,b_checked_neutral,b_grow_heap_remade,b_grow_table_remade,\
b_pm_private_mb,b_pm_title_private_mb,b_pm_title_mapped_mb,b_pm_host_private_mb,b_pm_host_mapped_mb,b_pm_image_mb,\
b_pm_biggest_host_mb,b_pm_no_address_mb,b_pm_walk_ms,b_shader_containers_mb,b_shaders_translated_mb,b_host_copies_mb,\
b_xmem_heap_mb,b_heaps_committed_mb,b_heaps_free_kept_mb,b_mi_commit_mb,b_mi_peak_mb,b_heap_system,\
b_windows_slot_mb,b_windows_held_mb,b_windows_touched_mb,b_async_landed,b_inplace_late_refused_mb,\
b_texpass_ms,b_texpass_n,b_texpass_max_ms,b_card_pauses,b_card_back_any,b_checked_kept,b_small_made,b_small_refused_full,\
b_texpass_aside_ms,b_texpass_wait_ms,b_texpass_left,b_texpass_stop_time,b_texpass_stop_bytes,\
b_sw_show_later,b_sw_unmake,b_sw_first_upload,b_sw_dynamic,b_sw_new_later,b_sw_waits,b_sw_not_made,b_sw_null,b_sw_cleared,\
b_card_guarded,b_small_kept,b_title_own_mb,b_host_private_mb,\
b_sub_ask_ms,b_sub_under_ms,b_sub_steps_ms,b_sub_refresh_ms,b_sub_refresh_one_ms,b_sub_copyfill_ms,b_sub_snap_ms,\
b_sub_cardcopy_ms,b_sub_send_ms,b_sub_lock_wait_ms,b_sub_flight_wait_ms,b_sub_heaps_ms,b_cp_send_copied_ms,\
b_rb_texback_ms,b_rb_texback_n,b_rust_live_mb,b_rust_big_mb,b_snapshot_pool_mb,b_title_sections_mb,\
b_heap_compact_ms,b_heap_compact_mb,b_sw_null_default,b_sw_default_given,b_from_base_other,\
b_rb_land_gather_ms,b_rb_land_scan_ms,b_rb_land_card_ms,b_rb_land_card_all_ms,b_rb_land_back_ms,b_rb_land_lock_ms,\
b_rb_land_notes_ms,b_rb_land_done_ms,b_rb_land_readbacks_ms,b_rb_land_rest_ms,b_rb_land_jobs,b_rb_land_pieces,b_rb_land_new_mb,\
b_win_ro_full,b_win_grown_written,b_win_ro_full_mb,b_buf_idle_let_go,b_buf_idle_ram_mb,b_rt_reclaimed,b_rt_reclaimed_mb,\
b_refresh_apart,\
b_rows_refreshes,b_rows_read_mb,b_rows_whole,b_rows_copies,b_rows_left_mb,b_heaps_both_skipped,b_sweep_weak_gone,\
b_l0_windows,b_l0_mb,b_l0_slots,b_l0_sweeps,b_shared_pressured,b_take_blocks_pages,b_take_blocks_same_mb,\
b_slots_beside,b_slots_inline,b_blind_once_skipped,b_flush_inline,b_copy_mips_fixed,\
b_pressure_on,b_pressure_looks,b_pressure_enters,b_pressure_unpaused,b_pressure_let_go,b_pressure_let_go_mb,\
b_small_ttl_gone,b_pressure_sparse,b_texpass_left_stop_first,b_texpass_left_quick,\
b_swn_show_later,b_swn_unmake,b_swn_first_upload,b_swn_dynamic,b_swn_new_later,b_swn_waits,b_swn_not_made,\
b_null_buffer,b_null_texture,b_null_other,b_clear_more,b_clear_masks,\
b_win_cells_marked,b_null_tex_ms,b_null_tex_nodim,b_null_tex_otherdim,b_null_tex_nostandin,b_null_uav,b_null_tex_fixed,\
b_pool_blocks_freed,b_pool_blocks_freed_mb,b_pool_grow_refused,b_drain_small_gone,b_drain_small_kept,\
b_texpass_prep_ms,b_texpass_other_ms,\
b_pool_starved,b_starved_small_gone,b_pool_usable_mb,\
b_room_by_blocks,b_pool_grow_held,b_held_grown,b_view_coarser\n";

/// Columns of [`HEADER`].
#[cfg(test)]
const COLUMNS: usize = 286;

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

/// Process and system memory, in MiB (faults: a count since the start).
#[derive(Clone, Copy, Default)]
struct HostMemSnapshot {
    proc_private_mb: u64,
    proc_ws_mb: u64,
    proc_peak_ws_mb: u64,
    page_fault_count: u64,
    sys_phys_avail_mb: u64,
    sys_commit_used_mb: u64,
    sys_commit_limit_mb: u64,
    sys_commit_avail_mb: u64,
}

fn snapshot_host_memory() -> HostMemSnapshot {
    let mut out = HostMemSnapshot::default();
    // SAFETY: zeroed Win32 output structures with their sizes set.
    unsafe {
        let mut pmc: PROCESS_MEMORY_COUNTERS_EX = std::mem::zeroed();
        pmc.cb = std::mem::size_of::<PROCESS_MEMORY_COUNTERS_EX>() as u32;
        if K32GetProcessMemoryInfo(GetCurrentProcess(), (&raw mut pmc).cast(), pmc.cb) != 0 {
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

/// One row, from the frame meter once a second.
pub(crate) fn record(w: FrameWindow) {
    let Some(csv_mutex) = csv() else {
        return;
    };
    let fg_mult = crate::streamline::shown_per_frame().max(1);
    let displayed_fps = w.rendered_fps * f64::from(fg_mult);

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
    let pressured = u8::from(crate::residency::pressured());

    let null_slot_clips = crate::descriptor::host::NULL_SLOT_CLIPS.load(Ordering::Relaxed);
    let max_title_slot = crate::descriptor::host::MAX_TITLE_SLOT.load(Ordering::Relaxed);
    let neutral_slots: u64 = crate::descriptor::host::NEUTRAL_KINDS.iter().map(|n| n.load(Ordering::Relaxed)).sum();
    let gone_neutral = crate::descriptor::host::GONE_NEUTRAL[0].load(Ordering::Relaxed);
    let tex_evicted = crate::resource::KINDS[2].load(Ordering::Relaxed);
    let tex_returned = crate::resource::KINDS[4].load(Ordering::Relaxed);
    let tex_wait_no_room = crate::draw::HEAP_TEXTURES_FULL.load(Ordering::Relaxed);
    let low_ram = u8::from(crate::residency::low_ram_mode());
    let xmem_title = u8::from(std::env::var("VICTORY_XMEM_USED").is_ok_and(|v| v.trim() == "title"));
    // B.6: what the process's memory and the card's spans are made of.
    let [card_copies, windows_card, arena_card, windows_mapped] = crate::shadow::span_parts().map(|b| b / MIB);
    let mirror_private = crate::shadow::PRIVATE_CPU_BYTES.load(Ordering::Relaxed) / MIB;
    let mirror_file = crate::shadow::FILE_CPU_BYTES.load(Ordering::Relaxed) / MIB;
    let sysmem_copies = crate::residency::fallback_live_bytes() / MIB;
    let upload_chunks = crate::host::ALIVE[2].load(Ordering::Relaxed) / MIB;
    let upload_other = crate::host::ALIVE[7].load(Ordering::Relaxed) / MIB;
    let [title_pages, title_committed] = [0, 1].map(|i| crate::TITLE_MEMORY[i].load(Ordering::Relaxed) / MIB);
    let pipelines_made = crate::pipeline::library::MADE.load(Ordering::Relaxed);
    let pipelines_loaded = crate::pipeline::library::LOADED.load(Ordering::Relaxed);
    let returned_kept = crate::resource::RETURNED_KEPT.load(Ordering::Relaxed);
    // B.7: title memory the GPU reads in place (`VICTORY_INPLACE_VIEW`, `VICTORY_INPLACE=3`).
    let direct = crate::residency::direct_live_bytes() / MIB;
    // B.8: small fills that went on without waiting (`VICTORY_FILL_TITLE=1`), per frame.
    let [fill_asked, fill_passed] = {
        static PREV: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];
        let frames = w.frames.max(1) as f64;
        [0, 1].map(|i| {
            let now = crate::host::FILL_TITLE_STATS[i].load(Ordering::Relaxed);
            now.saturating_sub(PREV[i].swap(now, Ordering::Relaxed)) as f64 / frames
        })
    };
    let waits = w.waits;
    // B.9: where textures are let go from, and what came back after slot eviction.
    let [evict_slot, evict_slot_back, evict_slot_back_fast] =
        [0, 3, 4].map(|i| crate::resource::SLOT_EVICT[i].load(Ordering::Relaxed));
    let evict_streamed = crate::resource::STREAMED_OUT[0].load(Ordering::Relaxed);
    let sampled_kept = crate::descriptor::SAMPLED_KEPT.load(Ordering::Relaxed);
    let pool_widest = crate::pool::texture_widest_free() / MIB;
    // B.9: system-memory copies by reason (order of `residency::Fallback`), MB alive.
    let sys = crate::residency::fallback_live_by_reason().map(|b| b / MIB);
    let [sys_switch_off, sys_not_eligible, sys_host, sys_budget, sys_cap, sys_failed, sys_view_copy] = sys;
    let sys_other = sys_switch_off + sys_host + sys_failed;
    // B.9: why title memory was not put in place, MB since the start.
    let [direct_not_open, direct_cap, direct_refused, direct_unavailable] =
        crate::residency::direct_refused_bytes().map(|b| b / MIB);
    let noopen = crate::inplace::NOT_OPENABLE_BYTES.each_ref().map(|b| b.load(Ordering::Relaxed) / MIB);
    // B.10: what the idle sweep's card rule let go since the start, and the windows of title
    // memory outside buffers alive (BAR or system memory alike).
    let [evict_sweep, evict_sweep_bytes] = crate::resource::SWEEP_GONE.each_ref().map(|c| c.load(Ordering::Relaxed));
    let [windows_n, windows_bytes, windows_asked, windows_grown] = crate::shadow::window_parts();
    // B.11: the texture line now (`VICTORY_ROOM_HEADROOM_MB`), what the idle sweep kept as held
    // lately, the card rule's counts (`VICTORY_SWEEP_CAPPED`), slots rewritten with another
    // texture (`VICTORY_KEEP_SHOWN`, `VICTORY_KEEP_SIZED`) and the slots growing windows made
    // again (`VICTORY_WINDOW_GROW`). Counts since the start.
    let room_line_mb = if vram_budget_mb == 0 { 0 } else { crate::resource::room_line(vram_budget_mb * MIB) / MIB };
    let held_kept = crate::resource::HELD_KEPT.load(Ordering::Relaxed);
    let capped = [
        crate::resource::C_LET_GO,
        crate::resource::C_BACK,
        crate::resource::C_PAUSED,
        crate::resource::C_UNREACHABLE,
        crate::resource::C_PROTECTED,
    ]
    .map(|i| crate::resource::CAPPED[i].load(Ordering::Relaxed));
    let rewrite_sized = crate::descriptor::host::REWRITTEN[1].load(Ordering::Relaxed);
    let rewrite_kept = crate::descriptor::host::REWRITTEN[4].load(Ordering::Relaxed);
    let checked_neutral = crate::descriptor::host::CHECKED[1].load(Ordering::Relaxed);
    let [grow_heap, grow_table] = [1, 2].map(|i| crate::shadow::GROWN[i].load(Ordering::Relaxed));
    // B.12: the process's memory by address (the always-on `process memory:` line's walk, every
    // five seconds, which `VICTORY_LOG=warn` hides), the layer's own holders that need no
    // lock, the allocator, the windows by holder, and the B.12 switches' counts.
    let pm = crate::procmem::census_parts();
    let pm_no_address = pm[0].saturating_sub(pm[1] + pm[3]);
    let [pm_private, pm_title_private, pm_title_mapped, pm_host_private, pm_host_mapped, pm_image, pm_biggest] =
        [pm[0], pm[1], pm[2], pm[3], pm[4], pm[5], pm[6]].map(|b| b / MIB);
    let [shader_containers, shaders_translated] = [pm[7], pm[8]].map(|b| b / MIB);
    let [heaps_committed, heaps_free_kept] = [pm[9] / MIB, pm[9].saturating_sub(pm[10]) / MIB];
    let pm_walk_ms = pm[11];
    let host_copies = crate::shadow::live_copies()[1] / MIB;
    let xmem_heap = crate::procmem::xmem_heap_bytes() / MIB;
    let [mi_commit, mi_peak] = crate::procmem::mimalloc_commit().map(|b| b / MIB);
    let heap_system = u8::from(crate::heap_is_system());
    let [windows_slot, windows_held, windows_touched] = crate::shadow::window_holds().map(|b| b / MIB);
    let async_landed = crate::host::ASYNC_LANDED.load(Ordering::Relaxed);
    let inplace_late_refused = crate::inplace::LATE_REFUSED[1].load(Ordering::Relaxed) / MIB;
    // B.13: the texture pass whole on the recording thread that ran it, this second (ms a frame,
    // passes, the longest ms); the card rule's pauses begun and copies it let go made again however
    // late (`VICTORY_SWEEP_CAPPED_BACK_S`); moved slots kept by `VICTORY_KEEP_SHOWN=checked`;
    // textures made small for want of room, and those not made small with the card past 97 %
    // (they show the stand-in until there is room). Counts since the start.
    let [texpass_us, texpass_n, texpass_max_us] = crate::draw::take_texture_pass_time();
    let texpass_ms = texpass_us as f64 / 1e3 / f64::from(w.frames.max(1));
    let texpass_max_ms = texpass_max_us as f64 / 1e3;
    let card_pauses = crate::resource::CAPPED[crate::resource::C_PAUSES].load(Ordering::Relaxed);
    let card_back_any = crate::resource::CAPPED[crate::resource::C_BACK_ANY].load(Ordering::Relaxed);
    let checked_kept = crate::descriptor::host::CHECKED[0].load(Ordering::Relaxed);
    let small_made = crate::resource::SMALL_COUNTS[0].load(Ordering::Relaxed);
    let small_refused_full = crate::resource::SMALL_WHY[8].load(Ordering::Relaxed);
    // B.14: the texture pass's sorting aside (`VICTORY_TEXTURE_PASS_ASIDE`), ms a frame, and the
    // lists' closes waiting for it, ms a frame; slots it left to the walk into the list; passes
    // stopped at their time and at their bytes. Stand-ins by place (`descriptor::host::why`), null
    // views instead of one (black), stand-ins of alpha 0 (`VICTORY_NEUTRAL_CLEAR`). The card rule's
    // looks too full to pause (`VICTORY_SWEEP_PAUSE_GUARD_MB`), small copies kept
    // (`VICTORY_SWEEP_KEEP_SMALL_KB`). The title's own memory by its counters and the rest of the
    // private bytes (`procmem::title_host_split`): no walk. Counts since the start.
    let frames = f64::from(w.frames.max(1));
    let [sort_us, _, _] = crate::draw::take_texture_sort_time();
    let texpass_aside_ms = sort_us as f64 / 1e3 / frames;
    static WAITED_BEFORE: AtomicU64 = AtomicU64::new(0);
    let waited = crate::host::aside::WAITED_TEXTURES.load(Ordering::Relaxed);
    let texpass_wait_ms = waited.saturating_sub(WAITED_BEFORE.swap(waited, Ordering::Relaxed)) as f64 / 1e3 / frames;
    let texpass_left = crate::draw::TEXTURE_PASS_LEFT.load(Ordering::Relaxed);
    let [stop_time, stop_bytes] = crate::draw::TEXTURE_PASS_STOPS.each_ref().map(|n| n.load(Ordering::Relaxed));
    let sw = crate::descriptor::host::NEUTRAL_WHY.each_ref().map(|n| n.load(Ordering::Relaxed));
    let sw_null: u64 = sw[crate::descriptor::host::why::NULL..].iter().sum();
    let sw_cleared = crate::descriptor::host::NEUTRAL_CLEARED.load(Ordering::Relaxed);
    let card_guarded = crate::resource::CAPPED[crate::resource::C_GUARDED].load(Ordering::Relaxed);
    let small_kept = crate::resource::SMALL_KEPT.load(Ordering::Relaxed);
    let [title_own, host_private] =
        crate::procmem::title_host_split(mem.proc_private_mb * MIB, crate::TITLE_MEMORY[1].load(Ordering::Relaxed))
            .map(|b| b / MIB);
    // B.15: the submitting thread's preparing by part, ms a frame (`host::SPLIT`, as the frame-rate
    // line's "preparing per frame" splits it; read before that line takes it): the write watch's
    // asking, the title's bytes under flights' writes, the lists' steps, the refreshes among them,
    // those one copy at a time before shader writes, the copies and fills, the snapshots, the
    // copies into card memory, the sending; ahead of these the wait for the submission lock and
    // for flights, the heaps' records (ahead and at the end). Then, on any thread, ms a frame:
    // CPU buffer copies sent up to their card copies (`shadow::send_copied`), texture read-backs
    // landed (`texback::land`) and how many. The layer's Rust blocks alive (`VICTORY_HEAP_COUNT=1`)
    // and of those the ones of 1 MiB or more; idle snapshot buffers kept; the title's physical
    // pages (sections: not private bytes). Heap compactions (`VICTORY_HEAP_COMPACT_S`): ms they
    // took this second and MB they gave back since the start. Slots of textures viewed without a
    // description that met the stand-in path, and those given a stand-in for it
    // (`VICTORY_NEUTRAL_DEFAULT_VIEW`); non-2D views of copies begun at a later level.
    let split = crate::host::split_now().map(|ns| ns as f64 / 1e6 / frames);
    let since = |at: &AtomicU64, now: u64| now.saturating_sub(at.swap(now, Ordering::Relaxed));
    static SENT_BEFORE: AtomicU64 = AtomicU64::new(0);
    static LANDED_BEFORE: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];
    static COMPACT_BEFORE: AtomicU64 = AtomicU64::new(0);
    let send_copied_ms =
        since(&SENT_BEFORE, crate::shadow::SEND_COPIED_NS.load(Ordering::Relaxed)) as f64 / 1e6 / frames;
    let landed = crate::texback::LANDED.each_ref().map(|n| n.load(Ordering::Relaxed));
    let texback_ms = since(&LANDED_BEFORE[0], landed[0]) as f64 / 1e6 / frames;
    let texback_n = since(&LANDED_BEFORE[1], landed[1]) as f64 / frames;
    let [rust_live, rust_big] = crate::rust_heap_live().map(|b| b / MIB);
    let snapshot_pool = crate::shadow::snapshot_pool_bytes() / MIB;
    let title_sections = crate::TITLE_MEMORY[0].load(Ordering::Relaxed) / MIB;
    let compacted = crate::procmem::COMPACTED.each_ref().map(|n| n.load(Ordering::Relaxed));
    let heap_compact_ms = since(&COMPACT_BEFORE, compacted[1]) as f64 / 1e3;
    let heap_compact_mb = compacted[2] / MIB;
    let [null_default, default_given] =
        crate::descriptor::host::NEUTRAL_DEFAULT.each_ref().map(|n| n.load(Ordering::Relaxed));
    let from_base_other = crate::descriptor::host::FROM_BASE_OTHER.load(Ordering::Relaxed);
    // B.16: the buffer copy-back at landing (`readback_ms`) by stage, ms a frame
    // (`crate::land::TOTALS`, as the frame-rate line's "landing per frame" splits it): which
    // pieces to fetch, looking through copies in the PC's memory (beside the fetch and after),
    // merging what was fetched (until the last job, and on all threads), merging the others,
    // waiting for the title's bytes going in, opening or noting guards, ranges done with,
    // read-backs/lists and the title told, the rest; then jobs, pieces and MB of 4 KiB pages
    // with a new byte, a frame. Since the start: windows made whole because their cell is
    // written (`VICTORY_WINDOW_GROW_READONLY`), windows shaders write grown (the frame-late
    // cases), MB the whole cells added; idle title buffer copies let go
    // (`VICTORY_BUFFER_COPY_IDLE_S`) and their MB of the PC's memory; dead render targets the
    // 5 s reclaim let go and their MB (`VICTORY_RT_RECLAIM_FIX` or not); ranges a submission
    // refreshed apart (`VICTORY_REFRESH_APART`).
    static LAND_BEFORE: [AtomicU64; crate::land::stat::COUNT] = [const { AtomicU64::new(0) }; crate::land::stat::COUNT];
    let land: Vec<f64> = (0..crate::land::stat::COUNT)
        .map(|i| since(&LAND_BEFORE[i], crate::land::TOTALS[i].load(Ordering::Relaxed)) as f64 / frames)
        .collect();
    let land_ms = |i: usize| land[i] / 1000.0;
    use crate::land::stat as ls;
    let rb_land = [
        land_ms(ls::GATHER),
        land_ms(ls::SCAN_BESIDE) + land_ms(ls::SCAN),
        land_ms(ls::CARD),
        land_ms(ls::CARD_ALL),
        land_ms(ls::BACK),
        land_ms(ls::LOCK),
        land_ms(ls::NOTES),
        land_ms(ls::DONE),
        land_ms(ls::READ_BACKS) + land_ms(ls::TOLD),
        land_ms(ls::REST),
    ];
    let (rb_jobs, rb_pieces, rb_new_mb) = (land[ls::JOBS], land[ls::PIECES], land[ls::NEW_PAGES] * 4096.0 / MIB as f64);
    let [win_ro_full, win_grown_written, win_ro_bytes] = crate::shadow::GROW_RO.each_ref().map(|n| n.load(Ordering::Relaxed));
    let buf_idle = crate::shadow::BUFFER_LET_GO.each_ref().map(|n| n.load(Ordering::Relaxed));
    let rt = crate::resource::RT_RECLAIMED.each_ref().map(|n| n.load(Ordering::Relaxed));
    let refresh_apart = crate::host::REFRESH_APART.load(Ordering::Relaxed);
    // B.17, all since the start: texture rows (`VICTORY_TEXTURE_ROWS`: refreshes by rows, MB
    // they read, whole refreshes after a first, copies by rows, MB those copies left out);
    // draws skipped for a missing heap (`VICTORY_HEAPS_BOTH`); views the weak buffer sweep
    // found let go (`VICTORY_SWEEP_WEAK`); idle windows whose slots went back to null, their
    // MB, the slots, sweeps under pressure (`VICTORY_L0_SLOT_EVICT`) and whether shared memory
    // is pressed now; pages looked at 4 KiB at a time with no landing noted and MB of them
    // not sent (`VICTORY_TAKE_BLOCKS`); lists' slots given back on `victory-slots` and inline
    // for want of room there (`VICTORY_SLOTS_BESIDE`).
    let rows = crate::texture::ROWS_STAT.each_ref().map(|n| n.load(Ordering::Relaxed));
    let heaps_both = crate::draw::HEAPS_BOTH_SKIPPED.load(Ordering::Relaxed);
    let sweep_weak_gone = crate::draw::SWEEP_WEAK[0].load(Ordering::Relaxed);
    let l0 = crate::shadow::SHOWN_LET_GO.each_ref().map(|n| n.load(Ordering::Relaxed));
    let shared_pressed = u8::from(crate::residency::shared_pressured());
    let take_blocks = crate::shadow::TAKE_BLOCKS.each_ref().map(|n| n.load(Ordering::Relaxed));
    let beside = crate::descriptor::SLOTS_BESIDE.each_ref().map(|n| n.load(Ordering::Relaxed));
    // Guarded texture checks passed over (`VICTORY_TEXTURE_BLIND_ONCE`), refresh flushes run
    // on the submitting thread (`VICTORY_FLUSH_INLINE_KB`), copies between levels of one
    // texture given their source state (`VICTORY_COPY_MIPS_FIX`).
    let blind_once = crate::texture::BLIND_ONCE.load(Ordering::Relaxed);
    let flush_inline = crate::shadow::FLUSH_INLINE.load(Ordering::Relaxed);
    let copy_mips = crate::list::COPY_MIPS_FIXED.load(Ordering::Relaxed);
    // B.18, all since the start: the idle sweep's pressure (`VICTORY_SWEEP_PRESSURE`: on now,
    // looks under it, times it began, pauses it overrode, copies let go under it and their MB,
    // small ones past their time to live, copies ordered first from blocks under half full); the
    // walks into the list that found the frame's time spent before their first slot, and those
    // that left the preparation to the sorting (`VICTORY_TEXTURE_PASS_ASIDE_SPAN`); null views
    // given instead of a stand-in by place (as `b_sw_*`) and by kind of view; stand-ins of alpha 0
    // for the formats `VICTORY_NEUTRAL_CLEAR_MASKS` adds, and stand-ins of 0 for masks.
    let pressure = crate::resource::PRESSURE.each_ref().map(|n| n.load(Ordering::Relaxed));
    let left_stops = crate::draw::TEXTURE_PASS_LEFT_STOPS.each_ref().map(|n| n.load(Ordering::Relaxed));
    let null_kind = crate::descriptor::host::NEUTRAL_NULL_KIND.each_ref().map(|n| n.load(Ordering::Relaxed));
    let masks = crate::descriptor::host::NEUTRAL_MASKS.each_ref().map(|n| n.load(Ordering::Relaxed));
    let swn: [u64; crate::descriptor::host::why::N] =
        std::array::from_fn(|i| sw[crate::descriptor::host::why::NULL + i]);
    // B.19, since the start: 4 MiB cells of windows marked written by a declared write
    // (`VICTORY_WINDOW_GROW_MARK_WRITES`); null texture views by reason (multisample, no
    // dimension, another dimension, no stand-in made, unordered access) and placed views given
    // their resource's own dimension (`VICTORY_NEUTRAL_PLACED_DIM`); empty texture blocks given back
    // to the card and their MB, blocks refused at the cap (`VICTORY_POOL_MAX_BLOCKS_MB`); small
    // copies drained from sparse blocks and kept in full ones (`VICTORY_SWEEP_DRAIN`). This second,
    // ms a frame: the texture passes' work before their loops, and the loops of passes other than
    // the frame's (neither capped by `VICTORY_TEXSPK_PASS_MS`).
    let cells_marked = crate::shadow::GROW_MARKED.load(Ordering::Relaxed);
    let null_why = crate::descriptor::host::NULL_TEXTURE_WHY.each_ref().map(|n| n.load(Ordering::Relaxed));
    let [blocks_freed, blocks_freed_mb, grow_refused] = crate::pool::b19_counts();
    let drain = crate::resource::DRAIN.each_ref().map(|n| n.load(Ordering::Relaxed));
    let [prep_ns, other_ns] = crate::draw::take_texture_pass_split();
    let texpass_prep_ms = prep_ns as f64 / 1e6 / frames;
    let texpass_other_ms = other_ns as f64 / 1e6 / frames;
    // B.20, since the start: sweeps that found the pool starved (`VICTORY_SWEEP_STARVED_MB`) and
    // small copies let go for it; the blocks' free part a piece can still take
    // (`VICTORY_POOL_ROOM_USABLE`), MB now.
    let starved = crate::resource::STARVED.each_ref().map(|n| n.load(Ordering::Relaxed));
    let pool_usable = crate::pool::usable_mb();
    // B.21, since the start: askings of the texture room answered by the blocks alone
    // (`VICTORY_ROOM_IN_BLOCKS`), blocks not made for it; host copies made again with finer levels
    // a view asked for (`resource::want_level`), and slot views shown from a coarser level than
    // they ask (magnified until then).
    let room_by_blocks = crate::resource::ROOM_BLOCKS.load(Ordering::Relaxed);
    let grow_held = crate::pool::GROW_HELD.load(Ordering::Relaxed);
    let held_grown = crate::resource::HELD[2].load(Ordering::Relaxed);
    let view_coarser = crate::descriptor::host::VIEW_COARSER.load(Ordering::Relaxed);

    if w.over_100ms > 0 {
        static STALL_LOGS: AtomicU64 = AtomicU64::new(0);
        let n = STALL_LOGS.fetch_add(1, Ordering::Relaxed) + 1;
        if n <= 10 || n.is_multiple_of(15) {
            // `page_faults_s` counts soft faults (write watch, guards) with the
            // hard ones: measured stages are looked at first.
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
                "frame stall (>100ms) breakdown"
            );
        }
    }

    let mut state = csv_mutex.lock().unwrap_or_else(|e| e.into_inner());
    let elapsed = state.started.elapsed().as_secs_f64();
    // Empty fields: no such counter in this base (see the module's note).
    let _ = writeln!(
        state.writer,
        "{elapsed:.2},{},{:.2},{},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{},{},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {},,,,{},{},{},{},{},{},,,{},,\
         ,,,,,,,,\
         {},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.1},{:.1},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {},{},{},{},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {:.2},{},{:.2},{},{},{},{},{},\
         {:.2},{:.2},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},\
         {:.2},{:.1},{},{},{},{},{:.1},{},{},{},{},\
         {:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.2},{:.1},{:.1},{:.2},\
         {},{},{},{},{},{},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},{},\
         {},{},{},{},{},{},{},{},{},{},{},{},{:.2},{:.2},{},{},{},\
         {},{},{},{}",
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
        pressured,
        null_slot_clips,
        max_title_slot,
        neutral_slots,
        tex_evicted,
        tex_returned,
        tex_wait_no_room,
        gone_neutral,
        low_ram,
        xmem_title,
        card_copies,
        windows_card,
        arena_card,
        windows_mapped,
        mirror_private,
        mirror_file,
        sysmem_copies,
        upload_chunks,
        upload_other,
        title_pages,
        title_committed,
        pipelines_made,
        pipelines_loaded,
        returned_kept,
        direct,
        waits[0],
        waits[1],
        waits[2],
        waits[3],
        waits[4],
        waits[5],
        waits[6],
        waits[7],
        waits[8],
        waits[9],
        fill_asked,
        fill_passed,
        evict_slot,
        evict_streamed,
        evict_slot_back,
        evict_slot_back_fast,
        sampled_kept,
        pool_widest,
        sys_budget,
        sys_cap,
        sys_not_eligible,
        sys_view_copy,
        sys_other,
        direct_not_open,
        direct_cap,
        direct_refused + direct_unavailable,
        noopen[0],
        noopen[1],
        noopen[2],
        noopen[3],
        evict_sweep,
        evict_sweep_bytes / MIB,
        windows_n,
        windows_bytes / MIB,
        windows_asked / MIB,
        windows_grown,
        room_line_mb,
        held_kept,
        capped[0],
        capped[1],
        capped[2],
        capped[3],
        capped[4],
        rewrite_sized,
        rewrite_kept,
        checked_neutral,
        grow_heap,
        grow_table,
        pm_private,
        pm_title_private,
        pm_title_mapped,
        pm_host_private,
        pm_host_mapped,
        pm_image,
        pm_biggest,
        pm_no_address / MIB,
        pm_walk_ms,
        shader_containers,
        shaders_translated,
        host_copies,
        xmem_heap,
        heaps_committed,
        heaps_free_kept,
        mi_commit,
        mi_peak,
        heap_system,
        windows_slot,
        windows_held,
        windows_touched,
        async_landed,
        inplace_late_refused,
        texpass_ms,
        texpass_n,
        texpass_max_ms,
        card_pauses,
        card_back_any,
        checked_kept,
        small_made,
        small_refused_full,
        texpass_aside_ms,
        texpass_wait_ms,
        texpass_left,
        stop_time,
        stop_bytes,
        sw[0],
        sw[1],
        sw[2],
        sw[3],
        sw[4],
        sw[5],
        sw[6],
        sw_null,
        sw_cleared,
        card_guarded,
        small_kept,
        title_own,
        host_private,
        split[0],
        split[1],
        split[2],
        split[6],
        split[9],
        split[7],
        split[3],
        split[4],
        split[5],
        split[11],
        split[13],
        split[14] + split[15],
        send_copied_ms,
        texback_ms,
        texback_n,
        rust_live,
        rust_big,
        snapshot_pool,
        title_sections,
        heap_compact_ms,
        heap_compact_mb,
        null_default,
        default_given,
        from_base_other,
        rb_land[0],
        rb_land[1],
        rb_land[2],
        rb_land[3],
        rb_land[4],
        rb_land[5],
        rb_land[6],
        rb_land[7],
        rb_land[8],
        rb_land[9],
        rb_jobs,
        rb_pieces,
        rb_new_mb,
        win_ro_full,
        win_grown_written,
        win_ro_bytes / MIB,
        buf_idle[0],
        buf_idle[2] / MIB,
        rt[0],
        rt[1] / MIB,
        refresh_apart,
        rows[0],
        rows[1] / MIB,
        rows[2],
        rows[3],
        rows[4] / MIB,
        heaps_both,
        sweep_weak_gone,
        l0[0],
        l0[1] / MIB,
        l0[2],
        l0[3],
        shared_pressed,
        take_blocks[0],
        take_blocks[1] / MIB,
        beside[0],
        beside[1],
        blind_once,
        flush_inline,
        copy_mips,
        pressure[crate::resource::P_ON],
        pressure[crate::resource::P_LOOKS],
        pressure[crate::resource::P_ENTERS],
        pressure[crate::resource::P_UNPAUSED],
        pressure[crate::resource::P_LET_GO],
        pressure[crate::resource::P_LET_GO_BYTES] / MIB,
        pressure[crate::resource::P_SMALL_TTL],
        pressure[crate::resource::P_SPARSE],
        left_stops[0],
        left_stops[1],
        swn[0],
        swn[1],
        swn[2],
        swn[3],
        swn[4],
        swn[5],
        swn[6],
        null_kind[0],
        null_kind[1],
        null_kind[2],
        masks[0],
        masks[1],
        cells_marked,
        null_why[crate::descriptor::host::NT_MS],
        null_why[crate::descriptor::host::NT_NO_DIM],
        null_why[crate::descriptor::host::NT_OTHER_DIM],
        null_why[crate::descriptor::host::NT_NO_STANDIN],
        null_why[crate::descriptor::host::NT_UAV],
        null_why[crate::descriptor::host::NT_FIXED],
        blocks_freed,
        blocks_freed_mb,
        grow_refused,
        drain[0],
        drain[1],
        texpass_prep_ms,
        texpass_other_ms,
        starved[0],
        starved[1],
        pool_usable,
        room_by_blocks,
        grow_held,
        held_grown,
        view_coarser,
    );
    let _ = state.writer.flush();
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_header_keeps_the_forks_columns_in_their_order() {
        let names: Vec<&str> = HEADER.trim_end().split(',').collect();
        assert_eq!(names.len(), COLUMNS);
        assert_eq!(names[0], "elapsed_s");
        assert_eq!(names[21], "proc_private_mb");
        assert_eq!(names[29], "dxgi_vram_used_mb");
        assert_eq!(names[46], "pressured");
        assert_eq!(names[63], "pool_moves_broken");
        assert_eq!(names[64..67], ["b_gone_neutral", "b_low_ram_mode", "b_xmem_title"]);
        assert_eq!(names[67], "b_card_copies_mb");
        assert_eq!(names[80], "b_returned_kept");
        assert_eq!(names[81], "b_direct_mb");
        assert_eq!(names[82], "b_settles");
        assert_eq!(names[91], "b_relay_idle_ms");
        assert_eq!(names[93], "b_fill_title_passed");
        assert_eq!(names[94], "b_evict_slot");
        assert_eq!(names[100], "b_sys_budget_mb");
        assert_eq!(names[111], "b_noopen_holes_mb");
        assert_eq!(names[112], "b_evict_sweep");
        assert_eq!(names[117], "b_windows_grown");
        assert_eq!(names[118], "b_room_line_mb");
        assert_eq!(names[129], "b_grow_table_remade");
        assert_eq!(names[130], "b_pm_private_mb");
        assert_eq!(names[137], "b_pm_no_address_mb");
        assert_eq!(names[145], "b_mi_commit_mb");
        assert_eq!(names[147], "b_heap_system");
        assert_eq!(names[152], "b_inplace_late_refused_mb");
        assert_eq!(names[153], "b_texpass_ms");
        assert_eq!(names[156], "b_card_pauses");
        assert_eq!(names[160], "b_small_refused_full");
        assert_eq!(names[161], "b_texpass_aside_ms");
        assert_eq!(names[166], "b_sw_show_later");
        assert_eq!(names[173], "b_sw_null");
        assert_eq!(names[175], "b_card_guarded");
        assert_eq!(names[178], "b_host_private_mb");
        assert_eq!(names[179], "b_sub_ask_ms");
        assert_eq!(names[184], "b_sub_copyfill_ms");
        assert_eq!(names[191], "b_cp_send_copied_ms");
        assert_eq!(names[194], "b_rust_live_mb");
        assert_eq!(names[198], "b_heap_compact_ms");
        assert_eq!(names[202], "b_from_base_other");
        assert_eq!(names[203], "b_rb_land_gather_ms");
        assert_eq!(names[215], "b_rb_land_new_mb");
        assert_eq!(names[216], "b_win_ro_full");
        assert_eq!(names[219], "b_buf_idle_let_go");
        assert_eq!(names[221], "b_rt_reclaimed");
        assert_eq!(names[223], "b_refresh_apart");
        assert_eq!(names[224], "b_rows_refreshes");
        assert_eq!(names[230], "b_sweep_weak_gone");
        assert_eq!(names[235], "b_shared_pressured");
        assert_eq!(names[239], "b_slots_inline");
        assert_eq!(names[242], "b_copy_mips_fixed");
        assert_eq!(names[243], "b_pressure_on");
        assert_eq!(names[251], "b_texpass_left_stop_first");
        assert_eq!(names[253], "b_swn_show_later");
        assert_eq!(names[256], "b_swn_dynamic");
        assert_eq!(names[260], "b_null_buffer");
        assert_eq!(names[264], "b_clear_masks");
        assert_eq!(names[265], "b_win_cells_marked");
        assert_eq!(names[266], "b_null_tex_ms");
        assert_eq!(names[271], "b_null_tex_fixed");
        assert_eq!(names[272], "b_pool_blocks_freed");
        assert_eq!(names[274], "b_pool_grow_refused");
        assert_eq!(names[276], "b_drain_small_kept");
        assert_eq!(names[277], "b_texpass_prep_ms");
        assert_eq!(names[278], "b_texpass_other_ms");
        assert_eq!(names[279], "b_pool_starved");
        assert_eq!(names[281], "b_pool_usable_mb");
        assert_eq!(names[282], "b_room_by_blocks");
        assert_eq!(names[285], "b_view_coarser");
    }
}
