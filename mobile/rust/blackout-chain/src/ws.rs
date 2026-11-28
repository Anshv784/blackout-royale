//! accountSubscribe over a websocket: every change to an account (your View ~20 times a second,
//! the Room) arrives on a channel. One background thread per subscription; dropping the handle
//! closes it.
use crate::keys::Pk;
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use serde_json::{json, Value};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{channel, Receiver};
use std::sync::Arc;
use std::time::Duration;
use tungstenite::{connect, Message};

pub struct Sub {
    pub rx: Receiver<Vec<u8>>,
    stop: Arc<AtomicBool>,
}
impl Drop for Sub {
    fn drop(&mut self) {
        self.stop.store(true, Ordering::Relaxed);
    }
}

pub fn subscribe(ws_url: &str, account: Pk) -> Result<Sub, String> {
    let (mut sock, _) = connect(ws_url).map_err(|e| format!("ws: {e}"))?;
    sock.send(Message::text(
        json!({ "jsonrpc": "2.0", "id": 1, "method": "accountSubscribe",
            "params": [account.b58(), { "encoding": "base64", "commitment": "processed" }] })
        .to_string(),
    ))
    .map_err(|e| format!("ws send: {e}"))?;
    // a read timeout lets the thread notice it should stop
    if let tungstenite::stream::MaybeTlsStream::Rustls(s) = sock.get_mut() {
        let _ = s.get_ref().set_read_timeout(Some(Duration::from_millis(500)));
    }
    let (tx, rx) = channel();
    let stop = Arc::new(AtomicBool::new(false));
    let st = stop.clone();
    std::thread::spawn(move || {
        let mut last_ping = std::time::Instant::now();
        while !st.load(Ordering::Relaxed) {
            match sock.read() {
                Ok(Message::Text(t)) => {
                    let v: Value = match serde_json::from_str(&t) {
                        Ok(v) => v,
                        Err(_) => continue,
                    };
                    if let Some(d) = v["params"]["result"]["value"]["data"][0].as_str() {
                        if let Ok(bytes) = B64.decode(d) {
                            if tx.send(bytes).is_err() {
                                break;
                            }
                        }
                    }
                }
                Ok(Message::Ping(p)) => {
                    let _ = sock.send(Message::Pong(p));
                }
                Ok(Message::Close(_)) => break,
                Ok(_) => {}
                Err(tungstenite::Error::Io(e)) if e.kind() == std::io::ErrorKind::WouldBlock || e.kind() == std::io::ErrorKind::TimedOut => {}
                Err(_) => break,
            }
            if last_ping.elapsed() > Duration::from_secs(20) {
                let _ = sock.send(Message::Ping(Vec::new().into()));
                last_ping = std::time::Instant::now();
            }
        }
        let _ = sock.close(None);
    });
    Ok(Sub { rx, stop })
}
