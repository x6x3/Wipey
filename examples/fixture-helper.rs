use std::os::unix::net::UnixStream;
fn main() {
    let mut args = std::env::args().skip(1);
    let mut s = UnixStream::connect(args.next().unwrap()).unwrap();
    assert_eq!(wipey::peer(&s).unwrap().to_string(), args.next().unwrap());

    let path = s.peer_addr().unwrap();
    let root = path
        .as_pathname()
        .unwrap()
        .parent()
        .unwrap()
        .join("Fixture");
    wipey::pipe(&root, &mut s).unwrap();
}
