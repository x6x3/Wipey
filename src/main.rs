use std::{
    io::{self, BufWriter},
    os::unix::net::UnixStream,
    path::Path,
    time::Duration,
};
fn main() -> io::Result<()> {
    let args: Vec<_> = std::env::args().collect();
    if args.len() != 3 || unsafe { libc::geteuid() } != 0 {
        return Err(io::Error::other("Administrator authorization required"));
    }
    let sock = UnixStream::connect(&args[1])?;
    if Some(wipey::peer(&sock)?) != args[2].parse().ok() {
        return Err(io::Error::other("Incorrect scanner client"));
    }
    sock.set_write_timeout(Some(Duration::from_secs(30)))?;
    wipey::pipe(Path::new("/"), &mut BufWriter::with_capacity(131072, sock))
}
