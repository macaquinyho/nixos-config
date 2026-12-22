use std::fmt;
use std::fs;
use std::io;
use std::os::unix::fs::MetadataExt;
use std::path::Path;

use nix::sched::{CloneFlags, unshare};
use nix::sys::signal::{SigSet, SigmaskHow, Signal, sigprocmask};
use nix::sys::wait::{WaitPidFlag, WaitStatus, waitpid};
use nix::unistd::{ForkResult, Pid, fork, getgid, getuid};

#[derive(Debug)]
pub enum Error {
    Unshare(nix::Error),
    IdMap(&'static str, io::Error),
    BlockSignals(nix::Error),
    Fork(nix::Error),
    Status(io::Error),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Error::Unshare(e) => write!(f, "unshare: {e}"),
            Error::IdMap(file, e) => write!(f, "/proc/self/{file}: {e}"),
            Error::BlockSignals(e) => write!(f, "block SIGCHLD: {e}"),
            Error::Fork(e) => write!(f, "fork: {e}"),
            Error::Status(e) => write!(f, "status: {e}"),
        }
    }
}

/// Creates a user and pid namespace, forks their init and writes its pid and pid
/// namespace to `status`. Must run single threaded, as unshare(CLONE_NEWUSER) requires.
pub fn init(status: &Path) -> Result<(), Error> {
    let (uid, gid) = (getuid(), getgid());
    unshare(CloneFlags::CLONE_NEWUSER | CloneFlags::CLONE_NEWPID).map_err(Error::Unshare)?;
    // the same ids inside, so sandboxes that join keep theirs
    fs::write("/proc/self/uid_map", format!("{uid} {uid} 1"))
        .map_err(|e| Error::IdMap("uid_map", e))?;
    fs::write("/proc/self/setgroups", "deny").map_err(|e| Error::IdMap("setgroups", e))?;
    fs::write("/proc/self/gid_map", format!("{gid} {gid} 1"))
        .map_err(|e| Error::IdMap("gid_map", e))?;

    let mut sigchld = SigSet::empty();
    sigchld.add(Signal::SIGCHLD);
    sigprocmask(SigmaskHow::SIG_BLOCK, Some(&sigchld), None).map_err(Error::BlockSignals)?;

    // SAFETY: single threaded, the child only reaps
    match unsafe { fork() }.map_err(Error::Fork)? {
        ForkResult::Child => reap(&sigchld),
        ForkResult::Parent { child } => write_status(status, child),
    }
}

// pid 1 gets no signal without a handler from inside its namespace, so members can't
// stop it. Blocked signals are still queued, which lets it wait for SIGCHLD.
fn reap(sigchld: &SigSet) -> ! {
    loop {
        let _ = sigchld.wait();
        while let Ok(status) = waitpid(None::<Pid>, Some(WaitPidFlag::WNOHANG)) {
            if status == WaitStatus::StillAlive {
                break;
            }
        }
    }
}

fn write_status(path: &Path, child: Pid) -> Result<(), Error> {
    let ns = fs::metadata(format!("/proc/{child}/ns/pid"))
        .map_err(Error::Status)?
        .ino();
    let tmp = path.with_extension("tmp");
    let json = format!("{{\"child-pid\": {child}, \"pid-namespace\": {ns}}}\n");
    fs::write(&tmp, json).map_err(Error::Status)?;
    fs::rename(&tmp, path).map_err(Error::Status)
}
