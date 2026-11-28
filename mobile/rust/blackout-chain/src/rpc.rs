//! JSON-RPC over HTTPS: the handful of calls the game makes (blocking; the Godot side runs them
//! on worker threads so a frame never waits on the network).
use crate::keys::Pk;
use base64::{engine::general_purpose::STANDARD as B64, Engine};
use serde_json::{json, Value};
use std::time::Duration;

pub type Res<T> = Result<T, String>;

#[derive(Clone)]
pub struct Rpc {
    url: String,
    agent: ureq::Agent,
}

impl Rpc {
    pub fn new(url: impl Into<String>) -> Rpc {
        let agent = ureq::AgentBuilder::new().timeout(Duration::from_secs(15)).build();
        Rpc { url: url.into(), agent }
    }
    pub fn url(&self) -> &str {
        &self.url
    }

    pub fn call(&self, method: &str, params: Value) -> Res<Value> {
        let body = json!({ "jsonrpc": "2.0", "id": 1, "method": method, "params": params });
        let resp = self.agent.post(&self.url).send_json(body).map_err(|e| format!("{method}: {e}"))?;
        let v: Value = resp.into_json().map_err(|e| format!("{method}: {e}"))?;
        if let Some(err) = v.get("error") {
            return Err(format!("{method}: {}", err.get("message").and_then(Value::as_str).unwrap_or(&err.to_string())));
        }
        Ok(v["result"].clone())
    }

    pub fn latest_blockhash(&self) -> Res<([u8; 32], u64)> {
        let v = self.call("getLatestBlockhash", json!([{ "commitment": "confirmed" }]))?;
        let hash = Pk::parse(v["value"]["blockhash"].as_str().ok_or("no blockhash")?).ok_or("bad blockhash")?;
        Ok((hash.0, v["value"]["lastValidBlockHeight"].as_u64().unwrap_or(0)))
    }

    pub fn block_height(&self) -> Res<u64> {
        self.call("getBlockHeight", json!([{ "commitment": "confirmed" }]))?.as_u64().ok_or("no height".into())
    }

    pub fn slot(&self) -> Res<u64> {
        self.call("getSlot", json!([]))?.as_u64().ok_or("no slot".into())
    }

    pub fn balance(&self, pk: &Pk) -> Res<u64> {
        let v = self.call("getBalance", json!([pk.b58(), { "commitment": "confirmed" }]))?;
        v["value"].as_u64().ok_or("no balance".into())
    }

    pub fn rent_exempt(&self, len: usize) -> Res<u64> {
        self.call("getMinimumBalanceForRentExemption", json!([len]))?.as_u64().ok_or("no rent".into())
    }

    fn data_of(v: &Value) -> Option<Vec<u8>> {
        if v.is_null() {
            return None;
        }
        B64.decode(v["data"][0].as_str()?).ok()
    }

    pub fn account(&self, pk: &Pk) -> Res<Option<Vec<u8>>> {
        let v = self.call("getAccountInfo", json!([pk.b58(), { "encoding": "base64", "commitment": "confirmed" }]))?;
        Ok(Self::data_of(&v["value"]))
    }

    pub fn accounts(&self, pks: &[Pk]) -> Res<Vec<Option<Vec<u8>>>> {
        let keys: Vec<String> = pks.iter().map(|p| p.b58()).collect();
        let v = self.call("getMultipleAccounts", json!([keys, { "encoding": "base64", "commitment": "confirmed" }]))?;
        Ok(v["value"].as_array().ok_or("no accounts")?.iter().map(Self::data_of).collect())
    }

    /// accounts of `program` with this size and these bytes at `offset`
    pub fn program_accounts(&self, program: &Pk, size: usize, offset: usize, bytes: &Pk) -> Res<Vec<(Pk, Vec<u8>)>> {
        let v = self.call(
            "getProgramAccounts",
            json!([program.b58(), { "encoding": "base64", "commitment": "confirmed",
                "filters": [{ "dataSize": size }, { "memcmp": { "offset": offset, "bytes": bytes.b58() } }] }]),
        )?;
        Ok(v.as_array()
            .ok_or("no program accounts")?
            .iter()
            .filter_map(|a| Some((Pk::parse(a["pubkey"].as_str()?)?, Self::data_of(&a["account"])?)))
            .collect())
    }

    pub fn send_raw(&self, raw: &[u8]) -> Res<String> {
        let v = self.call("sendTransaction", json!([B64.encode(raw), { "encoding": "base64", "skipPreflight": true, "maxRetries": 0 }]))?;
        v.as_str().map(String::from).ok_or("no signature".into())
    }

    /// None: not seen yet. Some(Ok): landed. Some(Err): failed on chain.
    pub fn signature_status(&self, sig: &str) -> Res<Option<Result<(), String>>> {
        let v = self.call("getSignatureStatuses", json!([[sig], { "searchTransactionHistory": false }]))?;
        let st = &v["value"][0];
        if st.is_null() {
            return Ok(None);
        }
        if !st["err"].is_null() {
            return Ok(Some(Err(st["err"].to_string())));
        }
        Ok(Some(Ok(())))
    }
}
