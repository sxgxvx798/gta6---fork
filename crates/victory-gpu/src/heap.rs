//! B.12 (RTX 5060 low-memory fork): ported from trustno1-coder/VIctory-NVIDIA
//! PR #4531 by AS-AI-DEV (2026-12-01, GPL-3.0, open, not merged upstream),
//! unchanged but for [`is_system`] (the telemetry CSV's `b_heap_system`). It
//! was measured on this very base (e1251c3) on an RTX 5060 Ti with 32 GB:
//! 1.2-1.5 GB less peak private memory with the switch. Set it in the
//! launcher's environment before `victory.exe` starts (the choice is made at
//! the first allocation, before `--set` is read); unset, nothing changes.
//!
//! The allocator of the layer's own Rust code: mimalloc, or the system's heap with
//! `VICTORY_ALLOCATOR=system`.
//!
//! mimalloc is the default since VIctory-NVIDIA v2026.11.30.01 (it keeps a
//! heap per thread: the submitting thread's thousands of small blocks a
//! submission do not meet the process heap's locks). What it costs is memory:
//! on a 32 GB PC where the frame does not wait for the submitting thread it
//! measured 1 to 1.5 GB more private memory for the same frame rate
//! (2026-11-30, mimalloc 0.1.48 on the base before). The switch is for such
//! PCs and for measuring.
//!
//! Only blocks of the layer's Rust code go there: the title's code, its C runtime,
//! the graphics runtime and the driver keep the process heap. The choice is
//! made at the first allocation, before any thread of the layer's starts, and never
//! changes, so every block is released to the allocator that made it.

use std::alloc::{GlobalAlloc, Layout, System};
use std::sync::atomic::{AtomicU8, AtomicU64, Ordering};

/// 0: not chosen yet; [`MIMALLOC`]; [`SYSTEM`].
static CHOICE: AtomicU8 = AtomicU8::new(0);
const MIMALLOC: u8 = 1;
const SYSTEM: u8 = 2;

#[cfg(windows)]
unsafe extern "system" {
    /// kernel32's, declared here: read without allocating.
    fn GetEnvironmentVariableA(name: *const u8, buffer: *mut u8, size: u32) -> u32;
}

/// Whether `VICTORY_ALLOCATOR` is `system`, read without allocating.
#[cfg(windows)]
fn system_asked() -> bool {
    let mut value = [0u8; 16];
    // SAFETY: a NUL-terminated name and a buffer of the length given.
    let len = unsafe { GetEnvironmentVariableA(c"VICTORY_ALLOCATOR".as_ptr().cast(), value.as_mut_ptr(), value.len() as u32) };
    let len = len as usize;
    len > 0 && len < value.len() && value[..len].eq_ignore_ascii_case(b"system")
}

/// Other targets keep mimalloc.
#[cfg(not(windows))]
fn system_asked() -> bool {
    false
}

#[inline]
fn choice() -> u8 {
    let c = CHOICE.load(Ordering::Relaxed);
    if c != 0 {
        return c;
    }
    // The first call is made before any other thread runs Rust code; were
    // two to race here, both read the same environment and choose alike.
    let c = if system_asked() { SYSTEM } else { MIMALLOC };
    COUNTING.store(count_asked(), Ordering::Relaxed);
    CHOICE.store(c, Ordering::Relaxed);
    c
}

/// B.15 (RTX 5060 low-memory fork): whether the blocks are counted (`VICTORY_HEAP_COUNT=1` in the
/// environment before the start; off by default), chosen with the allocator.
static COUNTING: std::sync::atomic::AtomicBool = std::sync::atomic::AtomicBool::new(false);

/// Bytes of the blocks alive, in [`STRIPES`] counters (a thread adds to the one its stack picks,
/// so that threads do not fight over one line), and of those of [`BIG`] bytes or more.
/// Wrapping: a block freed on another thread than made it subtracts from another stripe; only the
/// sum means anything.
#[repr(align(64))]
struct Stripe([AtomicU64; 2]);
const STRIPES: usize = 16;
static LIVE: [Stripe; STRIPES] = [const { Stripe([const { AtomicU64::new(0) }; 2]) }; STRIPES];
/// A block this large is a big one (tables, snapshots, translated shaders, bit sets).
const BIG: usize = 1 << 20;

/// Whether `VICTORY_HEAP_COUNT` is `1`, read without allocating.
#[cfg(windows)]
fn count_asked() -> bool {
    let mut value = [0u8; 4];
    // SAFETY: a NUL-terminated name and a buffer of the length given.
    let len = unsafe { GetEnvironmentVariableA(c"VICTORY_HEAP_COUNT".as_ptr().cast(), value.as_mut_ptr(), value.len() as u32) };
    len == 1 && value[0] == b'1'
}

#[cfg(not(windows))]
fn count_asked() -> bool {
    false
}

/// The stripe of the calling thread: by its stack's address.
#[inline]
fn stripe() -> &'static Stripe {
    let here = 0u8;
    &LIVE[(std::ptr::addr_of!(here) as usize >> 16) % STRIPES]
}

/// `size` bytes made (`made`) or freed.
#[inline]
fn count(size: usize, made: bool) {
    if !COUNTING.load(Ordering::Relaxed) {
        return;
    }
    let s = stripe();
    let add = |i: usize| {
        if made {
            s.0[i].fetch_add(size as u64, Ordering::Relaxed);
        } else {
            s.0[i].fetch_sub(size as u64, Ordering::Relaxed);
        }
    };
    add(0);
    if size >= BIG {
        add(1);
    }
}

/// The blocks' bytes alive, and of those of 1 MiB or more ([`COUNTING`]; zeros without it).
pub(crate) fn live() -> [u64; 2] {
    std::array::from_fn(|i| LIVE.iter().fold(0u64, |sum, s| sum.wrapping_add(s.0[i].load(Ordering::Relaxed))))
}

/// Whether the Windows heap was chosen (`VICTORY_ALLOCATOR=system`), once a
/// block was made.
pub(crate) fn is_system() -> bool {
    CHOICE.load(Ordering::Relaxed) == SYSTEM
}

/// The allocator of the layer's Rust code (see the module).
pub(crate) struct Heap;

// SAFETY: each call goes unchanged to one of two allocators, the same one
// for every call of the process (`choice` never changes once made).
unsafe impl GlobalAlloc for Heap {
    #[inline]
    unsafe fn alloc(&self, layout: Layout) -> *mut u8 {
        // SAFETY: the caller's contract, passed on.
        let at = unsafe { if choice() == MIMALLOC { mimalloc::MiMalloc.alloc(layout) } else { System.alloc(layout) } };
        if !at.is_null() {
            count(layout.size(), true);
        }
        at
    }

    #[inline]
    unsafe fn alloc_zeroed(&self, layout: Layout) -> *mut u8 {
        // SAFETY: the caller's contract, passed on.
        let at = unsafe { if choice() == MIMALLOC { mimalloc::MiMalloc.alloc_zeroed(layout) } else { System.alloc_zeroed(layout) } };
        if !at.is_null() {
            count(layout.size(), true);
        }
        at
    }

    #[inline]
    unsafe fn dealloc(&self, at: *mut u8, layout: Layout) {
        // SAFETY: the caller's contract, passed on; the block came from the same allocator.
        unsafe { if choice() == MIMALLOC { mimalloc::MiMalloc.dealloc(at, layout) } else { System.dealloc(at, layout) } }
        count(layout.size(), false);
    }

    #[inline]
    unsafe fn realloc(&self, at: *mut u8, layout: Layout, size: usize) -> *mut u8 {
        // SAFETY: the caller's contract, passed on; the block came from the same allocator.
        let more = unsafe { if choice() == MIMALLOC { mimalloc::MiMalloc.realloc(at, layout, size) } else { System.realloc(at, layout, size) } };
        if !more.is_null() {
            count(layout.size(), false);
            count(size, true);
        }
        more
    }
}

#[cfg(test)]
mod tests {
    use super::Heap;
    use std::alloc::{GlobalAlloc, Layout};

    /// A block is made, grown and released through the allocator chosen.
    #[test]
    fn blocks_go_and_come_back() {
        let layout = Layout::from_size_align(64, 16).unwrap();
        // SAFETY: a valid layout; the block is released with the layout it has.
        unsafe {
            let at = Heap.alloc_zeroed(layout);
            assert!(!at.is_null() && *at == 0);
            let more = Heap.realloc(at, layout, 4096);
            assert!(!more.is_null());
            Heap.dealloc(more, Layout::from_size_align(4096, 16).unwrap());
        }
    }
}
