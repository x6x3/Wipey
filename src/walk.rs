use crate::Info;
use std::{
    collections::HashSet,
    ffi::{CStr, CString, OsStr},
    fs::File,
    io, mem,
    os::unix::{
        ffi::OsStrExt,
        fs::MetadataExt,
        io::{AsRawFd, FromRawFd, IntoRawFd},
    },
    path::{Path, PathBuf},
};
pub enum Event<'a> {
    Directory(&'a str),
    File(&'a str, Info),
    Skipped(&'a Path),
    Denied(&'a Path),
}

fn issue(path: &Path, error: io::Error) -> Event<'_> {
    if error.kind() == io::ErrorKind::PermissionDenied {
        Event::Denied(path)
    } else {
        Event::Skipped(path)
    }
}
fn at(fd: i32, path: &OsStr) -> io::Result<File> {
    let name = CString::new(path.as_bytes())?;

    let raw = unsafe {
        libc::openat(
            fd,
            name.as_ptr(),
            libc::O_DIRECTORY | libc::O_CLOEXEC | libc::O_NOFOLLOW_ANY | libc::O_RDONLY,
        )
    };
    if raw < 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(unsafe { File::from_raw_fd(raw) })
}
fn open(path: &Path) -> io::Result<File> {
    match at(libc::AT_FDCWD, path.as_os_str()) {
        Err(e) if e.raw_os_error() == Some(libc::ENAMETOOLONG) => {
            let mut base = at(
                libc::AT_FDCWD,
                OsStr::new(if path.is_absolute() { "/" } else { "." }),
            )?;
            for part in path.iter().filter(|s| *s != "/") {
                base = at(base.as_raw_fd(), part)?;
            }
            Ok(base)
        }
        code => code,
    }
}
struct Directory(*mut libc::DIR);
impl Drop for Directory {
    fn drop(&mut self) {
        unsafe {
            libc::closedir(self.0);
        }
    }
}
impl Directory {
    fn new(file: File) -> io::Result<Self> {
        let dir = unsafe { libc::fdopendir(file.as_raw_fd()) };
        if dir.is_null() {
            return Err(io::Error::last_os_error());
        }

        let _ = file.into_raw_fd();
        Ok(Self(dir))
    }
    fn next(&mut self) -> io::Result<Option<&CStr>> {
        unsafe {
            *libc::__error() = 0;
            let entry = libc::readdir(self.0);
            if entry.is_null() {
                if *libc::__error() != 0 {
                    return Err(io::Error::last_os_error());
                }
                return Ok(None);
            }
            Ok(Some(CStr::from_ptr((*entry).d_name.as_ptr())))
        }
    }
}
fn stat(fd: i32, name: &CStr) -> io::Result<libc::stat> {
    let mut buf = mem::MaybeUninit::<libc::stat>::uninit();
    if unsafe {
        libc::fstatat(
            fd,
            name.as_ptr(),
            buf.as_mut_ptr(),
            libc::AT_SYMLINK_NOFOLLOW,
        )
    } != 0
    {
        return Err(io::Error::last_os_error());
    }
    Ok(unsafe { buf.assume_init() })
}
pub fn walk(
    root: &Path,
    mut send: impl FnMut(Event) -> io::Result<()>,
    stop: impl Fn() -> bool,
) -> io::Result<()> {
    let first = match open(root).and_then(|file| file.metadata()) {
        Ok(m) => m,
        Err(e) if e.kind() == io::ErrorKind::PermissionDenied => {
            send(Event::Denied(root))?;
            return Ok(());
        }
        Err(e) => return Err(e),
    };
    let data = Path::new("/System/Volumes/Data");
    let boot = root == Path::new("/");
    let mut devs = vec![first.dev()];
    let mut stack = Vec::<PathBuf>::new();

    if boot {
        match open(data).and_then(|d| d.metadata()) {
            Ok(md) => {
                devs.push(md.dev());
                stack.push(data.to_owned())
            }
            Err(e) => send(issue(data, e))?,
        }
    }
    stack.push(root.to_owned());
    let mut seen = HashSet::new();
    while let Some(dir) = stack.pop() {
        if stop() {
            break;
        }
        let file = match open(&dir) {
            Ok(v) => v,
            Err(e) => {
                send(issue(&dir, e))?;
                continue;
            }
        };
        let md = match file.metadata() {
            Ok(v) => v,
            Err(e) => {
                send(issue(&dir, e))?;
                continue;
            }
        };
        if !devs.contains(&md.dev()) || !seen.insert((md.dev(), md.ino())) {
            continue;
        }
        let fd = file.as_raw_fd();
        let mut list = match Directory::new(file) {
            Ok(v) => v,
            Err(e) => {
                send(issue(&dir, e))?;
                continue;
            }
        };
        let Some(path) = dir.to_str() else {
            send(Event::Skipped(&dir))?;
            continue;
        };
        send(Event::Directory(path))?;
        loop {
            if stop() {
                return Ok(());
            }
            let name = match list.next() {
                Ok(Some(n)) => n,
                Ok(None) => break,
                Err(e) => {
                    send(issue(&dir, e))?;
                    break;
                }
            };
            if matches!(name.to_bytes(), b"." | b"..") {
                continue;
            }
            let Ok(s) = name.to_str() else {
                send(Event::Skipped(&dir))?;
                continue;
            };
            let m = match stat(fd, name) {
                Ok(v) => v,
                Err(e) => {
                    send(issue(&dir.join(s), e))?;
                    continue;
                }
            };
            let dev = m.st_dev as u32 as u64;
            if !devs.contains(&dev) {
                continue;
            }
            match m.st_mode & libc::S_IFMT {
                libc::S_IFDIR => {
                    let child = dir.join(s);
                    if !boot || child != data {
                        stack.push(child)
                    }
                }
                libc::S_IFREG => send(Event::File(
                    s,
                    Info {
                        size: m.st_size as u64,
                        dev,
                        ino: m.st_ino,
                        time: m.st_mtime,
                        nano: m.st_mtime_nsec,
                    },
                ))?,
                _ => (),
            }
        }
    }
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn depth() {
        let path = std::env::temp_dir()
            .canonicalize()
            .unwrap()
            .join(format!("wipey-depth-{}", std::process::id()));
        std::fs::create_dir(&path).unwrap();
        let part = CString::new("nested".repeat(30)).unwrap();
        let mut dirs = vec![open(&path).unwrap()];
        for _ in 0..9 {
            let fd = dirs.last().unwrap().as_raw_fd();
            assert_eq!(unsafe { libc::mkdirat(fd, part.as_ptr(), 0o700) }, 0);
            dirs.push(at(fd, OsStr::from_bytes(part.to_bytes())).unwrap());
        }
        let name = CString::new("deep.txt").unwrap();
        let fd = dirs.last().unwrap().as_raw_fd();
        let f =
            unsafe { libc::openat(fd, name.as_ptr(), libc::O_WRONLY | libc::O_CREAT, 0o600i32) };
        assert!(f >= 0);
        unsafe { libc::close(f) };
        let mut found = false;
        walk(
            &path,
            |e| {
                if let Event::File("deep.txt", _) = e {
                    found = true
                }
                Ok(())
            },
            || false,
        )
        .unwrap();
        unsafe { libc::unlinkat(fd, name.as_ptr(), 0) };
        dirs.pop();
        for d in dirs.iter().rev() {
            assert_eq!(
                unsafe { libc::unlinkat(d.as_raw_fd(), part.as_ptr(), libc::AT_REMOVEDIR) },
                0
            )
        }
        std::fs::remove_dir(path).unwrap();
        assert!(found)
    }
}
