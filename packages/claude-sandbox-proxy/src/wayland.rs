use std::fmt;
use std::io;
use std::os::fd::AsFd;
use std::os::unix::net::UnixListener;
use std::path::{Path, PathBuf};

use wayland_client::globals::{BindError, GlobalError, GlobalListContents, registry_queue_init};
use wayland_client::protocol::wl_registry::WlRegistry;
use wayland_client::{
    ConnectError, Connection, Dispatch, DispatchError, QueueHandle, delegate_noop,
};
use wayland_protocols::wp::security_context::v1::client::wp_security_context_manager_v1::WpSecurityContextManagerV1;
use wayland_protocols::wp::security_context::v1::client::wp_security_context_v1::WpSecurityContextV1;

const SANDBOX_ENGINE: &str = "claude-sandbox";

#[derive(Debug)]
pub enum Error {
    Connect(ConnectError),
    Globals(GlobalError),
    NoSecurityContext(BindError),
    Bind(PathBuf, io::Error),
    Dispatch(DispatchError),
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter) -> fmt::Result {
        match self {
            Error::Connect(e) => write!(f, "connect to the compositor: {e}"),
            Error::Globals(e) => write!(f, "compositor globals: {e}"),
            Error::NoSecurityContext(e) => {
                write!(f, "compositor lacks wp_security_context_manager_v1: {e}")
            }
            Error::Bind(path, e) => write!(f, "bind {}: {e}", path.display()),
            Error::Dispatch(e) => write!(f, "compositor: {e}"),
        }
    }
}

struct State;

impl Dispatch<WlRegistry, GlobalListContents> for State {
    fn event(
        _: &mut Self,
        _: &WlRegistry,
        _: <WlRegistry as wayland_client::Proxy>::Event,
        _: &GlobalListContents,
        _: &Connection,
        _: &QueueHandle<Self>,
    ) {
    }
}

delegate_noop!(State: WpSecurityContextManagerV1);
delegate_noop!(State: WpSecurityContextV1);

/// Has the compositor in WAYLAND_DISPLAY serve restricted clients on a new socket at
/// `socket`, until every writer of stdin is gone. Stdin must be a pipe or FIFO.
pub fn listen(socket: &Path, app_id: String, instance_id: String) -> Result<(), Error> {
    let conn = Connection::connect_to_env().map_err(Error::Connect)?;
    let (globals, mut queue) = registry_queue_init::<State>(&conn).map_err(Error::Globals)?;
    let qh = queue.handle();
    let manager: WpSecurityContextManagerV1 = globals
        .bind(&qh, 1..=1, ())
        .map_err(Error::NoSecurityContext)?;

    let listener = UnixListener::bind(socket).map_err(|e| Error::Bind(socket.into(), e))?;
    let stdin = io::stdin();
    let context = manager.create_listener(listener.as_fd(), stdin.as_fd(), &qh, ());
    context.set_sandbox_engine(SANDBOX_ENGINE.into());
    context.set_app_id(app_id);
    context.set_instance_id(instance_id);
    context.commit();
    // the compositor keeps the listener, these objects only configure it
    context.destroy();
    manager.destroy();
    // protocol errors only arrive with the reply
    queue.roundtrip(&mut State).map_err(Error::Dispatch)?;
    Ok(())
}
