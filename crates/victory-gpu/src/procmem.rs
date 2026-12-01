//! What holds the process's memory, said in the log every five seconds, in
//! every build.
//!
//! `copystat`'s memory lines (diagnostics builds) sort the process's memory
//! by what the layer's own counters say. This looks at the address space
//! itself (a walk with `VirtualQuery`) and splits the committed pages by
//! what they are:
//!
//! - private pages and pages of sections at console addresses (below 1 TiB:
//!   the title's own heaps and its page views, as `copystat`'s memory map
//!   takes them);
//! - private and mapped pages at host addresses (the layer's heap, thread
//!   stacks, the card's driver, our mapped files, DirectStorage's views);
//! - images (the title's executable, its libraries, the system's).
//!
//! Beside them the counters of what the layer holds in its own memory that
//! need no lock to read (translated shaders, shader containers, the pipeline
//! library's file, host copies of title memory, texture staging, upload
//! buffers held by lists, `XMemAlloc` blocks), which only the code that makes
//! them can say.
//!
//! The line is `process memory:`. What the system counts as private and the
//! census does not find at console addresses or in our counters is "unnamed"
//! there; the process heaps' retained free blocks can be asked for with
//! `VICTORY_PROCESS_HEAPS=1` (it walks the process heaps, which takes their
//! locks: off by default). The walk runs on a thread of its own, so a slow
//! one holds up no frame; `VICTORY_PROCESS_MEMORY=0` leaves the line out.

use std::sync::atomic::{AtomicBool, AtomicU64, Ordering::Relaxed};

/// Console addresses lie below this; everything the host allocates, above.
///
/// B.14: not so on Windows. The host's heaps, the driver's and our own allocations come from the
/// bottom of the address space too, below 1 TiB: B.12 run 071406 found 19,728 MB private
/// "at console addresses" and 0 MB at host ones while the process heaps alone held 4,741 MB.
/// The split by this line is kept for the walk's line (as "below 1 TiB" and "above"); the CSV
/// tells the title's own memory by its counters instead (`crate::TITLE_MEMORY`: physical pages
/// and what it committed through `XMemVirtualAlloc`), see [`title_host_split`].
const HOST: usize = 1 << 40;

/// B.14: the private bytes `private` split into the title's own (what it committed through
/// `XMemVirtualAlloc`, at most `private`) and the rest (the layer, the driver, the system's
/// libraries), with no walk.
///
/// B.15: the title's physical pages are no longer counted in. They are views of sections
/// (`victory-hle`'s `XMemAllocatePhysicalPages`: `CreateFileMappingW` on the page file), whose
/// commit is the system's, not the process's private bytes: five seconds into B.13 run 074818 the
/// process had 6,068 MB private while the pages alone were 4,679 MB and the committed 2,996 MB.
/// B.14's split (pages + committed) gave the title 7,767 MB of 20,721 and the rest 12,954 MB; the
/// title's private part is its 3,088 MB committed, the rest 17,633 MB.
pub(crate) fn title_host_split(private: u64, title_committed: u64) -> [u64; 2] {
    let title = title_committed.min(private);
    [title, private - title]
}

/// `VICTORY_HEAP_COMPACT_S=<s>` (RTX 5060 low-memory fork, B.15; unset or 0: off; 10 to 600):
/// with the Windows heap for the layer's Rust code (`VICTORY_ALLOCATOR=system`), every so many
/// seconds a thread of its own asks the heap to give back the free memory it keeps committed
/// (`HeapCompact`). B.12 run 071406: 4,741 MB committed in the process heaps, 450 MB of it free.
/// The heap is locked while it compacts (allocations of other threads wait): the time is in the
/// CSV (`b_heap_compact_ms`), and the private bytes it gave back (`b_heap_compact_mb`).
fn compact_every_ms() -> u64 {
    static MS: std::sync::OnceLock<u64> = std::sync::OnceLock::new();
    *MS.get_or_init(|| compact_every_of(std::env::var("VICTORY_HEAP_COMPACT_S").ok().as_deref()))
}

/// [`compact_every_ms`] for a setting: 0 (off) unless 10 to 600 seconds.
fn compact_every_of(value: Option<&str>) -> u64 {
    value.and_then(|v| v.trim().parse::<u64>().ok()).filter(|s| (10..=600).contains(s)).map_or(0, |s| s * 1000)
}

/// Compactions run, microseconds they took, and private bytes the process had fewer after than
/// before each (none counted when it had more), since the start ([`compact_tick`]).
pub(crate) static COMPACTED: [AtomicU64; 3] = [const { AtomicU64::new(0) }; 3];

/// Called with the frame-rate line's five-second part: a compaction when one is due
/// ([`compact_every_ms`]), on a thread of its own, never two at once.
pub(crate) fn compact_tick() {
    static RUNNING: AtomicBool = AtomicBool::new(false);
    static LAST: AtomicU64 = AtomicU64::new(0);
    let every = compact_every_ms();
    if every == 0 || !crate::heap_is_system() {
        return;
    }
    let now = crate::host::coarse_ms();
    if now.saturating_sub(LAST.load(Relaxed)) < every || RUNNING.swap(true, Relaxed) {
        return;
    }
    LAST.store(now, Relaxed);
    let started = std::thread::Builder::new().name("victory-heap-compact".into()).spawn(|| {
        use windows_sys::Win32::System::Memory::{GetProcessHeap, HeapCompact};
        let before = process_memory().1;
        let began = std::time::Instant::now();
        // SAFETY: the process heap, which lives as long as the process; no flags.
        unsafe { HeapCompact(GetProcessHeap(), 0) };
        let took = began.elapsed().as_micros() as u64;
        let after = process_memory().1;
        COMPACTED[0].fetch_add(1, Relaxed);
        COMPACTED[1].fetch_add(took, Relaxed);
        COMPACTED[2].fetch_add(before.saturating_sub(after), Relaxed);
        RUNNING.store(false, Relaxed);
    });
    if started.is_err() {
        RUNNING.store(false, Relaxed);
    }
}
/// The regions at host addresses named in the line, largest first.
const BIGGEST: usize = 4;

/// Blocks of the title's general allocator that are alive (`XMemAlloc`
/// without a hook of the title's own: the layer's heap), and their bytes.
static HEAP_BLOCKS: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];
/// Physical-memory sections made (`XMemAllocatePhysicalPages`), and the
/// bytes they reserve; their committed part is in the census.
static SECTIONS: [AtomicU64; 2] = [const { AtomicU64::new(0) }; 2];

/// B.12 (RTX 5060 low-memory fork, telemetry CSV): the last walk's figures, in bytes, in the
/// order of [`census_parts`]. Zero until the first walk (`VICTORY_PROCESS_MEMORY=0`: never).
static LAST: [AtomicU64; 12] = [const { AtomicU64::new(0) }; 12];

/// The last walk ([`log`], every five seconds): the private bytes the system counted then;
/// private and mapped bytes at console addresses (the title's); private and mapped bytes at
/// host addresses (the layer's heap, stacks, the driver; mapped without the pipeline
/// library's file); images; the largest region at host addresses; shader containers' and
/// translated shaders' bytes; the process heaps' committed and allocated bytes (only with
/// `VICTORY_PROCESS_HEAPS=1`, else 0); and the walk's milliseconds. What the system counts
/// as private and the walk finds at no address (private minus both private figures) is
/// commit with no pages in our address space.
pub(crate) fn census_parts() -> [u64; 12] {
    LAST.each_ref().map(|v| v.load(Relaxed))
}

/// B.12: what `mi_process_info` says is committed now and at its peak. B.14: that is the
/// process's commit (the system's figure, `PagefileUsage`), not mimalloc's own: B.12 and B.13 runs
/// show `b_mi_commit_mb` equal to `proc_private_mb` row by row, with `VICTORY_ALLOCATOR=system`
/// too. Kept for the CSV's order; read it as the process's commit.
pub(crate) fn mimalloc_commit() -> [u64; 2] {
    unsafe extern "C" {
        fn mi_process_info(
            elapsed_msecs: *mut usize,
            user_msecs: *mut usize,
            system_msecs: *mut usize,
            current_rss: *mut usize,
            peak_rss: *mut usize,
            current_commit: *mut usize,
            peak_commit: *mut usize,
            page_faults: *mut usize,
        );
    }
    let (mut current, mut peak) = (0usize, 0usize);
    let none = std::ptr::null_mut();
    // SAFETY: mimalloc (linked as the global allocator's library in every build) fills the
    // two figures asked for and leaves the null ones alone.
    unsafe { mi_process_info(none, none, none, none, none, &mut current, &mut peak, none) };
    [current as u64, peak as u64]
}

/// An `XMemAlloc` block of `size` bytes was made (`made`) or freed.
pub fn heap_block(size: usize, made: bool) {
    if made {
        HEAP_BLOCKS[0].fetch_add(1, Relaxed);
        HEAP_BLOCKS[1].fetch_add(size as u64, Relaxed);
    } else {
        HEAP_BLOCKS[0].fetch_sub(1, Relaxed);
        HEAP_BLOCKS[1].fetch_sub(size as u64, Relaxed);
    }
}

/// B.12: the bytes of the title's `XMemAlloc` blocks alive (the layer's heap).
pub(crate) fn xmem_heap_bytes() -> u64 {
    HEAP_BLOCKS[1].load(Relaxed)
}

/// A section of physical pages of `bytes` bytes was made.
pub fn section_made(bytes: u64) {
    SECTIONS[0].fetch_add(1, Relaxed);
    SECTIONS[1].fetch_add(bytes, Relaxed);
}

/// What a committed region of the address space is.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) enum Kind {
    Private,
    Mapped,
    Image,
}

/// A committed region.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Region {
    pub(crate) base: usize,
    pub(crate) size: u64,
    pub(crate) kind: Kind,
}

/// The committed bytes of the address space by owner.
#[derive(Debug, Default, PartialEq, Eq)]
pub(crate) struct Census {
    pub(crate) regions: u64,
    /// Private pages at console addresses, and at host addresses.
    pub(crate) private: [u64; 2],
    /// Pages of sections (or files) at console addresses, and at host ones.
    pub(crate) mapped: [u64; 2],
    pub(crate) image: u64,
    /// The largest regions at host addresses: address, bytes, kind.
    pub(crate) biggest: Vec<(usize, u64, Kind)>,
}

/// Sorts committed `regions` by owner; `in_title` says whether an address
/// is the title's (a console address).
pub(crate) fn tally(regions: impl IntoIterator<Item = Region>, in_title: impl Fn(usize) -> bool) -> Census {
    let mut c = Census::default();
    for r in regions {
        c.regions += 1;
        let title = r.kind != Kind::Image && in_title(r.base);
        match (r.kind, title) {
            (Kind::Private, true) => c.private[0] += r.size,
            (Kind::Private, false) => c.private[1] += r.size,
            (Kind::Mapped, true) => c.mapped[0] += r.size,
            (Kind::Mapped, false) => c.mapped[1] += r.size,
            (Kind::Image, _) => c.image += r.size,
        }
        if !title && r.kind != Kind::Image {
            let at = c.biggest.partition_point(|&(_, b, _)| b >= r.size);
            if at < BIGGEST {
                c.biggest.insert(at, (r.base, r.size, r.kind));
                c.biggest.truncate(BIGGEST);
            }
        }
    }
    c
}

/// The committed regions of this process, by a walk over the address space.
fn committed_regions() -> Vec<Region> {
    use windows_sys::Win32::System::Memory::{
        MEM_COMMIT, MEM_IMAGE, MEM_MAPPED, MEM_PRIVATE, MEMORY_BASIC_INFORMATION, VirtualQuery,
    };
    let mut out = Vec::new();
    let mut at = 0usize;
    loop {
        // SAFETY: plain data the call fills in; it reads the address space's
        // bookkeeping, not the memory at `at`.
        let mut info: MEMORY_BASIC_INFORMATION = unsafe { std::mem::zeroed() };
        let read = unsafe { VirtualQuery(at as *const _, &mut info, size_of::<MEMORY_BASIC_INFORMATION>()) };
        if read == 0 || info.RegionSize == 0 {
            break;
        }
        if info.State == MEM_COMMIT {
            let kind = match info.Type {
                MEM_PRIVATE => Some(Kind::Private),
                MEM_MAPPED => Some(Kind::Mapped),
                MEM_IMAGE => Some(Kind::Image),
                _ => None,
            };
            if let Some(kind) = kind {
                out.push(Region { base: info.BaseAddress as usize, size: info.RegionSize as u64, kind });
            }
        }
        match (info.BaseAddress as usize).checked_add(info.RegionSize) {
            Some(next) if next > at => at = next,
            _ => break,
        }
    }
    out
}

/// The process's memory in bytes: in physical memory, and committed
/// (private bytes).
pub(crate) fn process_memory() -> (u64, u64) {
    use windows_sys::Win32::System::ProcessStatus::{K32GetProcessMemoryInfo, PROCESS_MEMORY_COUNTERS};
    use windows_sys::Win32::System::Threading::GetCurrentProcess;
    let mut c = PROCESS_MEMORY_COUNTERS { cb: size_of::<PROCESS_MEMORY_COUNTERS>() as u32, ..Default::default() };
    // SAFETY: our own process and a sized structure.
    unsafe { K32GetProcessMemoryInfo(GetCurrentProcess(), &mut c, c.cb) };
    (c.WorkingSetSize as u64, c.PagefileUsage as u64)
}

/// The PC's memory in bytes: physical memory free, and what is left to
/// commit.
pub(crate) fn system_memory() -> (u64, u64) {
    use windows_sys::Win32::System::SystemInformation::{GlobalMemoryStatusEx, MEMORYSTATUSEX};
    // SAFETY: plain data the call fills in.
    let mut m: MEMORYSTATUSEX = unsafe { std::mem::zeroed() };
    m.dwLength = size_of::<MEMORYSTATUSEX>() as u32;
    // SAFETY: a sized structure.
    unsafe { GlobalMemoryStatusEx(&mut m) };
    (m.ullAvailPhys, m.ullAvailPageFile)
}

/// What the process heaps hold: bytes allocated and bytes committed
/// (the difference is free but kept), and how many heaps.
fn heaps() -> (u64, u64, usize) {
    use windows_sys::Win32::System::Memory::{GetProcessHeaps, HEAP_SUMMARY, HeapSummary};
    // SAFETY: plain queries; the handle array is sized by the first call
    // (and some room for heaps made since).
    unsafe {
        let n = GetProcessHeaps(0, std::ptr::null_mut()) as usize;
        let mut handles = vec![std::ptr::null_mut(); n + 8];
        let n = (GetProcessHeaps(handles.len() as u32, handles.as_mut_ptr()) as usize).min(handles.len());
        let (mut allocated, mut committed) = (0u64, 0u64);
        for &h in &handles[..n] {
            let mut s: HEAP_SUMMARY = std::mem::zeroed();
            s.cb = size_of::<HEAP_SUMMARY>() as u32;
            if HeapSummary(h, 0, &mut s) != 0 {
                allocated += s.cbAllocated as u64;
                committed += s.cbCommitted as u64;
            }
        }
        (allocated, committed, n)
    }
}

/// Whether the line is made (`VICTORY_PROCESS_MEMORY=0`: not).
fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_PROCESS_MEMORY").is_none_or(|v| v != "0"))
}

/// Whether the address space is walked at all (`VICTORY_PROCMEM_WALK=1`; RTX 5060 low-memory
/// fork, B.14: off, so neither the line nor the CSV's `b_pm_*` walk figures are made).
///
/// Why: the walk (`VirtualQuery` over the whole address space, region by region) took 1,134 to
/// 1,603 ms every five seconds in B.13 run 074818 (`b_pm_walk_ms`) on the thread of its own; it
/// reads the process's address-space bookkeeping, which the title's mapping and committing (and
/// the page faults of every thread) take too. With `VICTORY_PROCESS_HEAPS=1` (B.12 run 071406)
/// the heaps' summaries took their locks besides: the submitting thread waited up to 1,405 ms
/// (`cpu_submit_ms` max). The title's and the layer's shares are told by counters instead (the
/// telemetry CSV's `b_title_*`, `b_host_*`), which need no walk.
fn walk_on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| walk_asked(std::env::var_os("VICTORY_PROCMEM_WALK").as_deref()))
}

/// [`walk_on`] from the switch's value (`None`: unset).
fn walk_asked(value: Option<&std::ffi::OsStr>) -> bool {
    value.is_some_and(|v| v == "1")
}

/// Starts the line on a thread of its own; called with the frame-rate
/// line's five-second part. A walk still running when the next is due is
/// not doubled.
pub(crate) fn line() {
    static WALKING: AtomicBool = AtomicBool::new(false);
    if !on() || !walk_on() || WALKING.swap(true, Relaxed) {
        return;
    }
    let started = std::thread::Builder::new().name("victory-process-memory".into()).spawn(|| {
        log();
        WALKING.store(false, Relaxed);
    });
    if started.is_err() {
        WALKING.store(false, Relaxed);
    }
}

fn log() {
    static N: AtomicU64 = AtomicU64::new(0);
    let started = std::time::Instant::now();
    let (working, private) = process_memory();
    let census = tally(committed_regions(), |at| at < HOST);
    let walked = started.elapsed();
    let mb = |b: u64| b >> 20;
    let (free, _) = system_memory();
    let [shaders, shader_bytes, translated, translated_bytes, library, saved, trimmed] = crate::pipeline::kept();
    let copies = crate::shadow::live_copies();
    let staging = crate::texture::live_staging_bytes();
    let [lists_held, lists_held_bytes] = [crate::host::ALIVE[6].load(Relaxed), crate::host::ALIVE[7].load(Relaxed)];
    let heap = [HEAP_BLOCKS[0].load(Relaxed), HEAP_BLOCKS[1].load(Relaxed)];
    let sections = [SECTIONS[0].load(Relaxed), SECTIONS[1].load(Relaxed)];
    // The pipeline library's file is mapped: file pages, not commit.
    let mapped_other = census.mapped[1].saturating_sub(library);
    // Ours, in the process's own commit. The texture staging and the upload
    // buffers are the card driver's (system memory it shares with the card).
    let ours = shader_bytes + translated_bytes + copies[1] + heap[1];
    let found = census.private[0] + census.mapped[0] + ours;
    let seen = census.private[0] + census.private[1] + census.mapped[0] + mapped_other;
    let heap_sums = std::env::var_os("VICTORY_PROCESS_HEAPS").is_some_and(|v| v != "0").then(heaps);
    for (at, v) in [
        private,
        census.private[0],
        census.mapped[0],
        census.private[1],
        mapped_other,
        census.image,
        census.biggest.iter().map(|&(_, b, _)| b).max().unwrap_or(0),
        shader_bytes,
        translated_bytes,
        heap_sums.map_or(0, |(_, committed, _)| committed),
        heap_sums.map_or(0, |(allocated, _, _)| allocated),
        walked.as_millis() as u64,
    ]
    .into_iter()
    .enumerate()
    {
        LAST[at].store(v, Relaxed);
    }
    let heaps = if let Some((allocated, committed, n)) = heap_sums {
        format!(
            "; the process's {n} heaps hold {} MB in blocks and {} MB committed ({} MB free but kept)",
            mb(allocated),
            mb(committed),
            mb(committed.saturating_sub(allocated))
        )
    } else {
        String::new()
    };
    let biggest: Vec<String> = census
        .biggest
        .iter()
        .map(|&(at, b, k)| format!("{at:#x} {} MB {}", mb(b), if k == Kind::Private { "private" } else { "mapped" }))
        .collect();
    tracing::info!(
        n = N.fetch_add(1, Relaxed) + 1,
        "process memory: {} MB private by the system ({} MB in memory), {} MB committed found by address in {} regions \
         ({} ms): at console addresses (the title's own) {} MB private and {} MB mapped ({} sections made, {} MB \
         reserved), at host addresses {} MB private (the layer's heap, stacks, the driver) and {} MB mapped (without the \
         pipeline library's file, {} MB), images {} MB; the PC has {} MB free | held by us, in the process: shader \
         containers {} ({} MB), translated shaders {} ({} MB host code), host copies of title memory {} ({} MB), XMem \
         heap blocks {} ({} MB); the pipeline library file {} MB, last save {} MB, {} MB let go from memory | in the \
         PC's memory shared with the card: staging of textures {} MB, upload buffers held by lists {} ({} MB) | named \
         {} MB, unnamed {} MB of the private bytes; largest at host addresses: {}{heaps}",
        mb(private),
        mb(working),
        mb(seen),
        census.regions,
        walked.as_millis(),
        mb(census.private[0]),
        mb(census.mapped[0]),
        sections[0],
        mb(sections[1]),
        mb(census.private[1]),
        mb(mapped_other),
        mb(library),
        mb(census.image),
        mb(free),
        shaders,
        mb(shader_bytes),
        translated,
        mb(translated_bytes),
        copies[0],
        mb(copies[1]),
        heap[0],
        mb(heap[1]),
        mb(library),
        mb(saved),
        mb(trimmed),
        mb(staging),
        lists_held,
        mb(lists_held_bytes),
        mb(found),
        mb(private.saturating_sub(found)),
        if biggest.is_empty() { "none".to_owned() } else { biggest.join(", ") },
    );
}

#[cfg(test)]
mod b14_tests {
    use super::{title_host_split, walk_asked};

    /// B.14: the walk only when asked (`VICTORY_PROCMEM_WALK=1`).
    #[test]
    fn the_walk_is_off_unless_asked() {
        assert!(!walk_asked(None));
        assert!(!walk_asked(Some(std::ffi::OsStr::new("0"))));
        assert!(walk_asked(Some(std::ffi::OsStr::new("1"))));
    }

    /// B.15: B.13 run 074818's figures: 20,721 MB private, the title's 3,088 MB committed (its
    /// 4,679 MB of pages are sections, not private); never more than all of it.
    #[test]
    fn the_title_and_the_rest_add_up() {
        assert_eq!(title_host_split(20_721, 3_088), [3_088, 17_633]);
        assert_eq!(title_host_split(2_000, 3_088), [2_000, 0]);
        assert_eq!(title_host_split(0, 0), [0, 0]);
    }

    /// B.15: the heap compacted only every 10 to 600 s when asked (`VICTORY_HEAP_COMPACT_S`).
    #[test]
    fn compaction_only_when_asked() {
        use super::compact_every_of;
        assert_eq!(compact_every_of(None), 0);
        assert_eq!(compact_every_of(Some("0")), 0);
        assert_eq!(compact_every_of(Some("5")), 0);
        assert_eq!(compact_every_of(Some("60")), 60_000);
        assert_eq!(compact_every_of(Some(" 600 ")), 600_000);
        assert_eq!(compact_every_of(Some("601")), 0);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn region(base: usize, size: u64, kind: Kind) -> Region {
        Region { base, size, kind }
    }

    #[test]
    fn regions_are_sorted_by_owner() {
        let title = |at: usize| (0x1000..0x9000).contains(&at);
        let c = tally(
            [
                region(0x1000, 10, Kind::Private),
                region(0x2000, 20, Kind::Mapped),
                region(0x10000, 30, Kind::Private),
                region(0x20000, 40, Kind::Mapped),
                region(0x30000, 50, Kind::Image),
                region(0x4000, 60, Kind::Image),
            ],
            title,
        );
        assert_eq!(c.private, [10, 30]);
        assert_eq!(c.mapped, [20, 40]);
        assert_eq!(c.image, 110, "an image is an image wherever it lies");
        assert_eq!(c.regions, 6);
    }

    #[test]
    fn the_largest_regions_at_host_addresses_are_named_in_order() {
        let c = tally((0..10).map(|i| region(0x10_0000 + i * 0x1000, (i as u64 % 5) * 7 + 1, Kind::Private)), |_| false);
        let sizes: Vec<u64> = c.biggest.iter().map(|b| b.1).collect();
        assert_eq!(sizes.len(), BIGGEST);
        assert!(sizes.windows(2).all(|w| w[0] >= w[1]), "{sizes:?}");
        assert_eq!(sizes[0], 29);
        let inside = tally([region(0x10, 1 << 30, Kind::Private)], |_| true);
        assert!(inside.biggest.is_empty(), "the title's own are not asked about");
    }

    #[test]
    fn a_walk_of_this_process_finds_what_it_holds() {
        let big = vec![1u8; 64 << 20];
        let c = tally(committed_regions(), |_| false);
        assert!(c.private[1] >= 64 << 20, "{} MB private", c.private[1] >> 20);
        assert!(c.image > 0);
        assert!(c.regions > 10);
        drop(big);
    }
}