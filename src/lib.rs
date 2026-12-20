pub mod walk;
use std::{
    ffi::{c_char, CStr, CString},
    fs,
    io::{self, BufReader, Read, Write},
    os::unix::{
        fs::MetadataExt,
        io::AsRawFd,
        net::{UnixListener, UnixStream},
    },
    path::Path,
    sync::{
        atomic::{AtomicBool, AtomicU64, Ordering::Relaxed},
        Arc, Mutex, OnceLock,
    },
    time::Duration,
};
use walk::Event;

#[repr(C)]
#[derive(Clone, Copy, Default, Debug, PartialEq)]
pub struct Info {
    size: u64,
    dev: u64,
    ino: u64,
    time: i64,
    nano: i64,
}
impl From<&fs::Metadata> for Info {
    fn from(m: &fs::Metadata) -> Self {
        Self {
            size: m.len(),
            dev: m.dev(),
            ino: m.ino(),
            time: m.mtime(),
            nano: m.mtime_nsec(),
        }
    }
}
struct File {
    dir: Arc<str>,
    name: Box<str>,
    info: Info,
    kind: usize,
    gone: AtomicBool,
}
fn group(name: &str) -> usize {
    let ext = name.rsplit_once('.').map(|(_, ext)| ext).unwrap_or("");
    match ext.to_ascii_lowercase().as_str() {
        "mov" | "mp4" | "m4v" | "mkv" | "avi" | "webm" | "mpg" | "mpeg" | "mts" | "wmv" => 0,
        "zip" | "gz" | "dmg" | "pkg" | "iso" | "7z" | "tar" | "rar" | "bz2" | "xz" | "ipa"
        | "xip" | "zst" | "ipsw" => 1,
        "jpg" | "jpeg" | "png" | "heic" | "raw" | "cr2" | "nef" | "arw" | "dng" | "psd" | "gif"
        | "webp" | "svg" | "tiff" | "tif" | "avif" => 2,
        "mp3" | "flac" | "m4a" | "aac" | "wav" | "aiff" | "ogg" | "alac" => 3,
        "doc" | "docx" | "pdf" | "txt" | "md" | "pages" | "numbers" | "key" | "xls" | "xlsx"
        | "csv" | "ppt" | "pptx" | "rtf" | "epub" => 4,
        _ => 5,
    }
}

#[derive(Default)]
pub struct Job {
    files: OnceLock<Vec<File>>,
    count: AtomicU64,
    bytes: AtomicU64,
    bins: [AtomicU64; 6],
    skip: AtomicU64,
    deny: AtomicU64,
    hint: OnceLock<CString>,
    block: OnceLock<CString>,
    error: AtomicU64,
    link: AtomicBool,
    stop: AtomicBool,
    fail: AtomicBool,
    port: Mutex<Option<UnixListener>>,
    conn: Mutex<Option<UnixStream>>,
}
#[derive(Default)]
struct Builder {
    dir: Option<Arc<str>>,
    files: Vec<File>,
}
fn bump(n: &AtomicU64, size: u64) {
    let _ = n.try_update(Relaxed, Relaxed, |x| Some(x.saturating_add(size)));
}
impl Builder {
    fn add(&mut self, j: &Job, tag: u8, s: &str, info: Info) -> io::Result<()> {
        match tag {
            1 => self.dir = Some(Arc::from(s)),
            2 => {
                let dir = self
                    .dir
                    .as_ref()
                    .ok_or_else(|| io::Error::other("No parent"))?;
                let kind = group(s);
                bump(&j.bins[kind], info.size);
                self.files.push(File {
                    dir: dir.clone(),
                    name: s.into(),
                    kind,
                    info,
                    gone: AtomicBool::new(false),
                });
                j.count.fetch_add(1, Relaxed);
                bump(&j.bytes, info.size);
            }
            3 | 4 => {
                if tag == 4 {
                    j.deny.fetch_add(1, Relaxed);
                    j.block.get_or_init(|| CString::new(s).unwrap_or_default());
                }
                j.skip.fetch_add(1, Relaxed);
                j.hint.get_or_init(|| CString::new(s).unwrap_or_default());
            }
            _ => return Err(io::Error::other("Unexpected scan record")),
        }
        Ok(())
    }
}
fn parts(event: Event<'_>) -> (u8, std::borrow::Cow<'_, str>, Info) {
    match event {
        Event::Directory(d) => (1, d.into(), Info::default()),
        Event::File(n, m) => (2, n.into(), m),
        Event::Denied(p) => (4, p.to_string_lossy(), Info::default()),
        Event::Skipped(p) => (3, p.to_string_lossy(), Info::default()),
    }
}
pub fn peer(sock: &UnixStream) -> io::Result<u32> {
    let (mut uid, mut gid) = (0, 0);
    if unsafe { libc::getpeereid(sock.as_raw_fd(), &mut uid, &mut gid) } != 0 {
        return Err(io::Error::last_os_error());
    }
    Ok(uid)
}
pub fn pipe(root: &Path, out: &mut impl Write) -> io::Result<()> {
    walk::walk(
        root,
        |event| {
            let (tag, s, m) = parts(event);
            out.write_all(&[tag])?;
            out.write_all(&(s.len() as u32).to_le_bytes())?;
            out.write_all(s.as_bytes())?;
            if tag == 2 {
                for x in [m.size, m.dev, m.ino, m.time as u64, m.nano as u64] {
                    out.write_all(&x.to_le_bytes())?
                }
            }
            Ok(())
        },
        || false,
    )?;
    out.write_all(&[0])?;
    out.flush()
}
fn recv(j: &Job, b: &mut Builder, mut r: impl Read) -> io::Result<()> {
    let mut buf = Vec::new();
    while !j.stop.load(Relaxed) {
        let mut tag = [0];
        r.read_exact(&mut tag)?;
        if tag[0] == 0 {
            return Ok(());
        }
        let mut n = [0; 4];
        r.read_exact(&mut n)?;
        let len = u32::from_le_bytes(n) as usize;
        if len > 65536 {
            return Err(io::Error::other("Invalid path length"));
        }
        buf.resize(len, 0);
        r.read_exact(&mut buf)?;
        let s = std::str::from_utf8(&buf).map_err(io::Error::other)?;
        let mut m = Info::default();
        if tag[0] == 2 {
            let mut read = || -> io::Result<u64> {
                let mut a = [0; 8];
                r.read_exact(&mut a)?;
                Ok(u64::from_le_bytes(a))
            };
            m = Info {
                size: read()?,
                dev: read()?,
                ino: read()?,
                time: read()? as i64,
                nano: read()? as i64,
            };
        }
        b.add(j, tag[0], s, m)?;
    }
    Ok(())
}
fn serve(j: &Job, b: &mut Builder, uid: u32) -> io::Result<()> {
    let sock = j
        .port
        .lock()
        .unwrap()
        .take()
        .ok_or_else(|| io::Error::other("No listener"))?;
    sock.set_nonblocking(true)?;
    let start = std::time::Instant::now();
    while !j.stop.load(Relaxed) {
        if start.elapsed() > Duration::from_secs(180) {
            return Err(io::Error::from_raw_os_error(libc::ETIMEDOUT));
        }
        match sock.accept() {
            Ok((pipe, _)) => {
                if peer(&pipe)? != uid {
                    continue;
                }

                pipe.set_nonblocking(false)?;
                pipe.set_read_timeout(Some(Duration::from_secs(90)))?;
                j.link.store(true, Relaxed);

                *j.conn.lock().unwrap() = Some(pipe.try_clone()?);
                let done = recv(j, b, BufReader::with_capacity(131072, pipe));
                j.conn.lock().unwrap().take();
                return done.map_err(|e| {
                    if matches!(
                        e.kind(),
                        io::ErrorKind::WouldBlock | io::ErrorKind::TimedOut
                    ) {
                        io::Error::from_raw_os_error(libc::ETIMEDOUT)
                    } else {
                        e
                    }
                });
            }
            Err(e) if e.kind() == io::ErrorKind::Interrupted => continue,
            Err(e) if e.kind() == io::ErrorKind::WouldBlock => {
                if j.fail.load(Relaxed) {
                    return Err(io::Error::other("Authorization failed"));
                }
                std::thread::sleep(Duration::from_millis(50))
            }
            Err(e) => return Err(e),
        }
    }
    Ok(())
}

#[no_mangle]
pub extern "C" fn wnew() -> *mut Job {
    Box::into_raw(Box::default())
}
#[no_mangle]
pub unsafe extern "C" fn wdrop(p: *mut Job) {
    drop(Box::from_raw(p))
}
unsafe fn text<'a>(p: *const c_char) -> &'a str {
    CStr::from_ptr(p).to_str().unwrap_or("")
}
#[no_mangle]
pub unsafe extern "C" fn wbind(j: &Job, p: *const c_char) -> bool {
    if let Ok(sock) = UnixListener::bind(text(p)) {
        *j.port.lock().unwrap() = Some(sock);
        true
    } else {
        false
    }
}
#[no_mangle]
pub extern "C" fn wfail(j: &Job) {
    j.fail.store(true, Relaxed)
}
#[no_mangle]
pub extern "C" fn wstop(j: &Job) {
    j.stop.store(true, Relaxed);
    if let Some(pipe) = j.conn.lock().unwrap().as_ref() {
        let _ = pipe.shutdown(std::net::Shutdown::Both);
    }
}
#[no_mangle]
pub extern "C" fn wlive(j: &Job, key: i32) -> u64 {
    match key {
        0 => &j.count,
        1 => &j.bytes,
        3 => &j.deny,
        10 => &j.error,
        11 => return u64::from(j.link.load(Relaxed)),
        4..=9 => &j.bins[key as usize - 4],
        _ => &j.skip,
    }
    .load(Relaxed)
}
#[no_mangle]
pub unsafe extern "C" fn wscan(j: &Job, p: *const c_char, deep: bool) -> i32 {
    let mut b = Builder::default();
    let code = if deep {
        serve(j, &mut b, 0)
    } else {
        walk::walk(
            Path::new(text(p)),
            |event| {
                let (tag, s, m) = parts(event);
                b.add(j, tag, &s, m)
            },
            || j.stop.load(Relaxed),
        )
    };
    let _ = j.files.set(b.files);
    if j.stop.load(Relaxed) {
        1
    } else if let Err(e) = code {
        j.error.store(e.raw_os_error().unwrap_or(0) as u64, Relaxed);
        2
    } else {
        0
    }
}
#[derive(Default)]
pub struct View {
    rows: Vec<usize>,
    sums: [u64; 6],
    nums: [u64; 6],
    sum: u64,
    peak: u64,
}
#[cfg(test)]
fn query(j: &Job, term: &str, kind: i32, key: i32, asc: bool) -> View {
    build(j, term, kind, key, asc, 0)
}
fn build(j: &Job, term: &str, kind: i32, key: i32, asc: bool, floor: u64) -> View {
    let mut v = View::default();
    let Some(files) = j.files.get() else { return v };
    let term = term.to_lowercase();
    let find = memchr::memmem::Finder::new(term.as_bytes());
    let fits = |s: &str| find.find(s.to_lowercase().as_bytes()).is_some();
    let mut last = None;
    let mut hit = false;
    for (i, f) in files.iter().enumerate() {
        if f.gone.load(Relaxed) {
            continue;
        }
        v.sums[f.kind] = v.sums[f.kind].saturating_add(f.info.size);
        v.nums[f.kind] += 1;
        if f.info.size < floor || (kind >= 0 && kind as usize != f.kind) {
            continue;
        }
        if !term.is_empty() {
            if term.contains('/') {
                if !fits(&Path::new(&*f.dir).join(&*f.name).to_string_lossy()) {
                    continue;
                }
            } else {
                let ptr = f.dir.as_ptr();
                if last != Some(ptr) {
                    hit = fits(&f.dir);
                    last = Some(ptr)
                }
                if !hit && !fits(&f.name) {
                    continue;
                }
            }
        }
        v.rows.push(i);
        v.sum = v.sum.saturating_add(f.info.size);
        v.peak = v.peak.max(f.info.size);
    }
    v.rows.sort_unstable_by(|&a, &b| {
        let (x, y) = (&files[a], &files[b]);
        let order = match key {
            0 => x.name.cmp(&y.name),
            1 => x.dir.cmp(&y.dir),
            2 => x.info.time.cmp(&y.info.time),
            _ => x.info.size.cmp(&y.info.size),
        };
        (if asc { order } else { order.reverse() }).then_with(|| a.cmp(&b))
    });
    v
}
#[no_mangle]
pub unsafe extern "C" fn wfind(
    j: &Job,
    p: *const c_char,
    kind: i32,
    key: i32,
    asc: bool,
    floor: u64,
) -> *mut View {
    Box::into_raw(Box::new(build(j, text(p), kind, key, asc, floor)))
}
#[no_mangle]
pub unsafe extern "C" fn wend(v: *mut View) {
    drop(Box::from_raw(v))
}
#[no_mangle]
pub extern "C" fn wsum(v: &View, k: usize, count: bool) -> u64 {
    if k >= 6 {
        if count {
            v.rows.len() as u64
        } else {
            v.sum
        }
    } else if count {
        v.nums[k]
    } else {
        v.sums[k]
    }
}
#[no_mangle]
pub extern "C" fn wmax(v: &View) -> u64 {
    v.peak
}
#[no_mangle]
pub extern "C" fn wid(v: &View, row: usize) -> usize {
    v.rows.get(row).copied().unwrap_or(usize::MAX)
}
fn file(j: &Job, id: usize) -> Option<&File> {
    j.files.get()?.get(id)
}
#[no_mangle]
pub extern "C" fn winfo(j: &Job, id: usize) -> Info {
    file(j, id).map(|f| f.info).unwrap_or_default()
}
#[no_mangle]
pub extern "C" fn whide(j: &Job, id: usize, flag: bool) {
    if let Some(f) = file(j, id) {
        f.gone.store(flag, Relaxed)
    }
}
fn path(f: &File) -> std::path::PathBuf {
    Path::new(&*f.dir).join(&*f.name)
}
#[no_mangle]
pub extern "C" fn wsame(j: &Job, id: usize) -> bool {
    let Some(f) = file(j, id) else { return false };
    fs::symlink_metadata(path(f)).is_ok_and(|m| m.is_file() && Info::from(&m) == f.info)
}
#[no_mangle]
pub extern "C" fn wtext(j: &Job, id: usize, key: i32) -> *mut c_char {
    if key == 3 {
        return j.hint.get().cloned().unwrap_or_default().into_raw();
    }
    if key == 4 {
        return j.block.get().cloned().unwrap_or_default().into_raw();
    }
    let Some(f) = file(j, id) else {
        return CString::default().into_raw();
    };
    let s = match key {
        0 => CString::new(&*f.name),
        1 => CString::new(&*f.dir),
        _ => CString::new(path(f).to_str().unwrap()),
    };
    s.unwrap_or_default().into_raw()
}
#[no_mangle]
pub unsafe extern "C" fn wfree(p: *mut c_char) {
    drop(CString::from_raw(p))
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::os::unix::fs::symlink;
    struct Fixture(std::path::PathBuf);
    impl Fixture {
        fn new() -> Self {
            static N: AtomicU64 = AtomicU64::new(0);
            let dir = std::env::temp_dir().canonicalize().unwrap().join(format!(
                "wipey-{}-{}",
                std::process::id(),
                N.fetch_add(1, Relaxed)
            ));
            fs::create_dir(&dir).unwrap();
            let deep = dir.join(".hidden/Tools.app/Contents/a/b/c");
            fs::create_dir_all(&deep).unwrap();
            fs::write(dir.join("A.mov"), [0; 900]).unwrap();
            fs::write(deep.join("A.mov"), [0; 10]).unwrap();
            fs::write(deep.join("Résumé\nnotes.PDF"), []).unwrap();
            fs::hard_link(dir.join("A.mov"), dir.join("link.mov")).unwrap();
            symlink(&dir, deep.join("cycle")).unwrap();
            symlink(dir.join("A.mov"), dir.join("skip")).unwrap();
            Self(dir)
        }
        fn scan(&self) -> Job {
            let j = Job::default();
            let s = CString::new(self.0.to_str().unwrap()).unwrap();
            assert_eq!(unsafe { wscan(&j, s.as_ptr(), false) }, 0);
            j
        }
    }
    impl Drop for Fixture {
        fn drop(&mut self) {
            fs::remove_dir_all(&self.0).unwrap()
        }
    }
    #[test]
    fn index() {
        let j = Fixture::new().scan();
        let v = query(&j, "missing", -1, 0, false);
        let id = wid(&v, 0);
        assert_eq!(id, usize::MAX);
        assert!(!wsame(&j, id));
        assert_eq!(winfo(&j, id), Info::default());
        whide(&j, id, true);
        unsafe {
            let s = wtext(&j, id, 2);
            assert!(CStr::from_ptr(s).is_empty());
            wfree(s);
        }
        assert_eq!(query(&j, "", -1, 3, false).rows.len(), 4);
    }
    #[test]
    fn huge() {
        let j = Job::default();
        let mut b = Builder::default();
        b.add(&j, 1, "/sample", Info::default()).unwrap();
        for name in ["one.pdf", "two.pdf", "movie.mov"] {
            b.add(
                &j,
                2,
                name,
                Info {
                    size: u64::MAX,
                    ..Info::default()
                },
            )
            .unwrap();
        }
        let _ = j.files.set(b.files);
        let v = query(&j, "", -1, 3, false);
        assert_eq!(v.sums[4], u64::MAX);
        assert_eq!(v.sum, u64::MAX);
        assert_eq!(wlive(&j, 1), u64::MAX);
    }
    #[test]
    fn deny() {
        let j = Job::default();
        let mut b = Builder::default();
        b.add(&j, 3, "/gone", Info::default()).unwrap();
        b.add(&j, 4, "/locked", Info::default()).unwrap();
        assert_eq!(j.hint.get().unwrap().as_bytes(), b"/gone");
        assert_eq!(j.block.get().unwrap().as_bytes(), b"/locked");
    }
    #[test]
    fn fail() {
        let dir = Fixture::new();
        let j = Job::default();
        let p = CString::new(dir.0.join("scan").to_str().unwrap()).unwrap();
        assert!(unsafe { wbind(&j, p.as_ptr()) });
        wfail(&j);
        assert_eq!(unsafe { wscan(&j, p.as_ptr(), true) }, 2);
        assert_eq!(wlive(&j, 11), 0);
    }
    #[test]
    fn order() {
        let j = Fixture::new().scan();
        for asc in [true, false] {
            let v = query(&j, "", -1, 3, asc);
            let mut sizes: Vec<_> = v.rows.iter().map(|&id| winfo(&j, id).size).collect();
            if !asc {
                sizes.reverse()
            }
            assert_eq!(sizes, [0, 10, 900, 900]);
            assert_eq!(v.sum, 1810);
        }
    }
    #[test]
    fn wait() {
        let dir = Fixture::new();
        let sock = dir.0.join("scan");
        let j = Arc::new(Job::default());
        *j.port.lock().unwrap() = Some(UnixListener::bind(&sock).unwrap());
        let _conn = UnixStream::connect(sock).unwrap();
        let task = j.clone();
        let read = std::thread::spawn(move || {
            serve(&task, &mut Builder::default(), unsafe { libc::getuid() })
        });
        for _ in 0..100 {
            if j.conn.lock().unwrap().is_some() {
                break;
            }
            std::thread::sleep(Duration::from_millis(5));
        }
        assert!(j.conn.lock().unwrap().is_some());
        wstop(&j);
        let _ = read.join().unwrap();
        assert!(j.conn.lock().unwrap().is_none());
    }
    #[test]
    fn delay() {
        let dir = Fixture::new();
        let sock = dir.0.join("scan");
        let j = Job::default();
        *j.port.lock().unwrap() = Some(UnixListener::bind(&sock).unwrap());
        let send = std::thread::spawn(move || {
            let mut pipe = UnixStream::connect(sock).unwrap();
            std::thread::sleep(Duration::from_millis(250));
            let mut bytes = vec![];
            crate::pipe(&dir.0, &mut bytes)?;
            for chunk in bytes.chunks(31) {
                pipe.write_all(chunk)?;
                std::thread::sleep(Duration::from_millis(4));
            }
            Ok::<(), io::Error>(())
        });
        let mut b = Builder::default();
        let done = serve(&j, &mut b, unsafe { libc::getuid() });
        let sent = send.join().unwrap();
        done.unwrap();
        sent.unwrap();
        assert_eq!(b.files.len(), 4);
    }
    #[test]
    fn perms() {
        use std::os::unix::fs::PermissionsExt;
        if unsafe { libc::geteuid() } == 0 {
            return;
        }
        let dir = Fixture::new();
        let shut = dir.0.join(".hidden");
        fs::set_permissions(&shut, fs::Permissions::from_mode(0)).unwrap();
        let j = dir.scan();
        let mut msg = Vec::new();
        pipe(&dir.0, &mut msg).unwrap();
        fs::set_permissions(&shut, fs::Permissions::from_mode(0o700)).unwrap();
        assert_eq!(wlive(&j, 3), 1);
        let copy = Job::default();
        recv(&copy, &mut Builder::default(), msg.as_slice()).unwrap();
        assert_eq!(wlive(&copy, 3), 1);
        assert_eq!(wlive(&copy, 2), 1);
        assert_eq!(wlive(&copy, 0), 2);
    }
    #[test]
    fn peak() {
        let j = Fixture::new().scan();
        assert_eq!(wmax(&query(&j, "", -1, 0, true)), 900);
        assert_eq!(wmax(&query(&j, "contents", 0, 1, false)), 10);
        assert_eq!(wmax(&build(&j, "", -1, 3, false, 901)), 0);
    }
    #[test]
    fn banks() {
        let j = Fixture::new().scan();
        let v = query(&j, "", -1, 3, false);
        let mut sum = 0;
        for k in 0..6 {
            let n = wlive(&j, 4 + k);
            assert_eq!(n, v.sums[k as usize]);
            sum += n;
        }
        assert_eq!(sum, wlive(&j, 1));
    }
    #[test]
    fn floor() {
        let j = Fixture::new().scan();
        assert_eq!(build(&j, "", 0, 3, false, 900).rows.len(), 2);
        assert_eq!(build(&j, "", -1, 3, false, 901).rows.len(), 0);
        assert_eq!(build(&j, "contents", 0, 3, false, 10).sum, 10);
    }
    #[test]
    fn kinds() {
        let j = Fixture::new().scan();
        assert_eq!(query(&j, "RÉSumé", 4, 0, true).rows.len(), 1);
        assert_eq!(query(&j, "contents", 0, 3, true).sum, 10);
        assert_eq!(query(&j, "c/A.MOV", -1, 3, true).rows.len(), 1);
        assert_eq!(query(&j, "absent", -1, 0, true).rows.len(), 0);
    }
    #[test]
    fn stale() {
        let dir = Fixture::new();
        let j = dir.scan();
        let id = query(&j, "notes", -1, 0, true).rows[0];
        assert!(wsame(&j, id));
        fs::write(path(file(&j, id).unwrap()), [3]).unwrap();
        assert!(!wsame(&j, id));
        whide(&j, id, true);
        assert_eq!(query(&j, "", -1, 0, true).rows.len(), 3);
        whide(&j, id, false);
        assert_eq!(query(&j, "", -1, 0, true).rows.len(), 4);
    }
    #[test]
    fn relay() {
        let dir = Fixture::new();
        let (left, right) = UnixStream::pair().unwrap();
        assert_eq!(peer(&left).unwrap(), unsafe { libc::getuid() });
        pipe(&dir.0, &mut &right).unwrap();
        let j = Job::default();
        let mut b = Builder::default();
        recv(&j, &mut b, left).unwrap();
        assert_eq!(b.files.len(), 4);
        assert_eq!(wlive(&j, 1), 1810);
    }
    #[test]
    fn split() {
        assert!(recv(
            &Job::default(),
            &mut Builder::default(),
            &[1, 5, 0, 0, 0, 65][..]
        )
        .is_err());
    }
    #[test]
    fn abort() {
        let dir = Fixture::new();
        let j = Job::default();
        wstop(&j);
        let s = CString::new(dir.0.to_str().unwrap()).unwrap();
        assert_eq!(unsafe { wscan(&j, s.as_ptr(), false) }, 1);
        assert_eq!(wlive(&j, 0), 0);
        drop(dir);
        assert_eq!(unsafe { wscan(&Job::default(), s.as_ptr(), false) }, 2);
    }

    #[test]
    #[ignore = "run with cargo test --release --lib million -- --ignored --nocapture"]
    fn load() {
        let j = Job::default();
        let mut b = Builder::default();
        let start = std::time::Instant::now();
        for i in 0..1000000 {
            if i % 100 == 0 {
                b.add(&j, 1, &format!("/Example/{i}"), Info::default())
                    .unwrap()
            }
            let info = Info {
                size: (i * 10007) % 1000000,
                ..Default::default()
            };
            b.add(&j, 2, &format!("Export-{i}.mov"), info).unwrap();
        }
        let _ = j.files.set(b.files);
        let built = start.elapsed();
        let v = query(&j, "", -1, 3, false);
        let sort = start.elapsed();
        assert_eq!(v.rows.len(), 1000000);
        assert_eq!(winfo(&j, v.rows[0]).size, 999999);
        assert_eq!(query(&j, "Export-999", 0, 3, true).rows.len(), 1111);
        eprintln!(
            "1M synthetic files: build {:?}, sort {:?}, filter {:?}",
            built,
            sort - built,
            start.elapsed() - sort
        );
    }
}
