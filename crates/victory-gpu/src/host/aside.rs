//! Work for a list that a thread of ours does while the title records on:
//! the pass over the heap's buffer views (`crate::draw`), which took 12 to 17
//! ms of one recording thread at the frame's first list that needs it, with
//! the submission of that list, and of those behind it, waiting.
//! `VICTORY_HEAP_PASS_ASIDE=0`: done where it is needed, as before.
//!
//! What it finds are refreshes of host copies, which are steps of the list
//! for its submission, and what it makes are descriptors, which the card
//! reads when the list runs: both are there when the list is closed
//! (`HostList::close` waits, or `Host::submit` with
//! `VICTORY_COMING_AT_SUBMIT=1`), and the refreshes stand at the place in the
//! list's steps where the pass was begun.

use super::*;

/// A host copy, and the title memory of it (from, to).
pub(crate) type Refresh = (std::sync::Arc<crate::shadow::Shadow>, u64, u64);

/// What is being found, until it is.
pub(crate) struct Coming<T>(Mutex<Option<T>>, std::sync::Condvar);

/// Since the last frame line: microseconds lists waited at their close (or submission).
pub(crate) static WAITED: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
/// B.14: the same for the texture pass's sorting (`crate::draw`, `VICTORY_TEXTURE_PASS_ASIDE`),
/// since the start.
pub(crate) static WAITED_TEXTURES: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);

impl<T> Coming<T> {
    /// What was found.
    pub(crate) fn wait(&self) -> T {
        self.wait_counted(&WAITED, "a list waits for the heap's views")
    }

    /// [`Coming::wait`], its wait counted in `waited`, under `span`.
    pub(crate) fn wait_counted(&self, waited: &std::sync::atomic::AtomicU64, span: &'static str) -> T {
        let began = std::time::Instant::now();
        let _waiting = crate::timeline::span(span);
        let mut found = self.0.lock().unwrap_or_else(|e| e.into_inner());
        loop {
            if let Some(found) = found.take() {
                waited.fetch_add(began.elapsed().as_micros() as u64, Ordering::Relaxed);
                return found;
            }
            found = self.1.wait(found).unwrap_or_else(|e| e.into_inner());
        }
    }

    fn found(&self, what: T) {
        *self.0.lock().unwrap_or_else(|e| e.into_inner()) = Some(what);
        self.1.notify_all();
    }
}

pub(crate) fn on() -> bool {
    static ON: OnceLock<bool> = OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_HEAP_PASS_ASIDE").is_none_or(|v| v != "0"))
}

type Job = Box<dyn FnOnce() + Send>;

/// `work` begins on the thread for it, one after another; here and now if
/// there is no such thread.
pub(crate) fn begin(work: impl FnOnce() -> Vec<Refresh> + Send + 'static) -> std::sync::Arc<Coming<Vec<Refresh>>> {
    // (However it ends, the list that waits goes on.)
    begin_with(Kind::Views, "beside: the heap's views", work, Vec::new)
}

/// [`begin`] for work of any kind (RTX 5060 low-memory fork, B.14, after ViceLite a059fdd51 and
/// 2ed0b62e0): `work` runs on the thread for its kind, its result is had with
/// [`Coming::wait_counted`], and a panic of it is `none`.
pub(crate) fn begin_with<T: Send + 'static>(
    kind: Kind,
    span: &'static str,
    work: impl FnOnce() -> T + Send + 'static,
    none: impl FnOnce() -> T + Send + 'static,
) -> std::sync::Arc<Coming<T>> {
    let coming = std::sync::Arc::new(Coming(Mutex::new(None), std::sync::Condvar::new()));
    let told = coming.clone();
    let job: Job = Box::new(move || {
        let _aside = crate::timeline::span(span);
        let found = match std::panic::catch_unwind(std::panic::AssertUnwindSafe(work)) {
            Ok(found) => found,
            Err(_) => none(),
        };
        told.found(found);
    });
    enqueue(kind, job);
    coming
}

/// The kinds of work, each on a thread of its own: the texture pass (`crate::draw`,
/// `VICTORY_TEXTURE_PASS_ASIDE`) must not wait behind the pass over the heap's buffer views; both
/// are waited for at the same list's close.
#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub(crate) enum Kind {
    /// The pass over the heap's buffer views ([`begin`]).
    Views,
    /// The frame's texture pass.
    Textures,
}

impl Kind {
    fn name(self) -> &'static str {
        match self {
            Kind::Views => "victory-aside",
            Kind::Textures => "victory-textures",
        }
    }
}

/// `job` begins on the thread for its kind, one after another; here and now if there is no such
/// thread.
fn enqueue(kind: Kind, job: Job) {
    static THREADS: Mutex<Vec<(Kind, std::sync::mpsc::Sender<Job>)>> = Mutex::new(Vec::new());
    let thread = {
        let mut threads = THREADS.lock().unwrap_or_else(|e| e.into_inner());
        if let Some((_, send)) = threads.iter().find(|(k, _)| *k == kind) {
            Some(send.clone())
        } else {
            let (send, jobs) = std::sync::mpsc::channel::<Job>();
            let name = kind.name();
            let spawned = std::thread::Builder::new()
                .name(name.into())
                .spawn(move || {
                    crate::cores::keep_on_fast_cores(name);
                    // (The submitting thread waits for its pass at the lists' close.)
                    let mut priority = crate::cores::Priority::new();
                    jobs.into_iter().for_each(|job| {
                        priority.keep();
                        job()
                    })
                })
                .ok();
            if spawned.is_some() {
                threads.push((kind, send.clone()));
            }
            spawned.map(|_| send)
        }
    };
    match thread {
        Some(send) => {
            // A thread that ended: its work is done where it stands, and the next of the kind
            // gets a thread again.
            if let Err(std::sync::mpsc::SendError(job)) = send.send(job) {
                THREADS.lock().unwrap_or_else(|e| e.into_inner()).retain(|(k, _)| *k != kind);
                job();
            }
        }
        None => job(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn what_is_found_is_waited_for_and_a_panic_lets_the_list_go_on() {
        let (go, wait) = std::sync::mpsc::channel::<()>();
        let coming = begin(move || {
            let _ = wait.recv();
            Vec::new()
        });
        assert!(coming.0.lock().unwrap().is_none());
        go.send(()).unwrap();
        assert!(coming.wait().is_empty());
        assert!(begin(|| panic!("a panic of the work")).wait().is_empty());
        assert!(begin(Vec::new).wait().is_empty());
    }

    /// B.14: work of another kind runs on its own thread and is not held up behind the views'.
    #[test]
    fn the_texture_kind_does_not_wait_behind_the_views() {
        static WAITED: std::sync::atomic::AtomicU64 = std::sync::atomic::AtomicU64::new(0);
        let (go, wait) = std::sync::mpsc::channel::<()>();
        let views = begin(move || {
            let _ = wait.recv();
            Vec::new()
        });
        let textures = begin_with(Kind::Textures, "test", || vec![(7u32, 9u64)], Vec::new);
        assert_eq!(textures.wait_counted(&WAITED, "test"), vec![(7, 9)]);
        go.send(()).unwrap();
        assert!(views.wait().is_empty());
        let panicked = begin_with(Kind::Textures, "test", || -> Vec<(u32, u64)> { panic!("a panic of the work") }, Vec::new);
        assert!(panicked.wait_counted(&WAITED, "test").is_empty());
    }
}
