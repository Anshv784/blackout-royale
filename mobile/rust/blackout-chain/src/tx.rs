//! Legacy Solana transactions: compile the message, sign, serialize (what web3.js Transaction does).
use crate::keys::{Keypair, Pk};

#[derive(Clone, Copy, Debug)]
pub struct Meta {
    pub key: Pk,
    pub signer: bool,
    pub writable: bool,
}
pub const fn w(key: Pk) -> Meta {
    Meta { key, signer: false, writable: true }
}
pub const fn r(key: Pk) -> Meta {
    Meta { key, signer: false, writable: false }
}
pub const fn ws(key: Pk) -> Meta {
    Meta { key, signer: true, writable: true }
}
pub const fn rs(key: Pk) -> Meta {
    Meta { key, signer: true, writable: false }
}

#[derive(Clone, Debug)]
pub struct Ix {
    pub program: Pk,
    pub accounts: Vec<Meta>,
    pub data: Vec<u8>,
}

fn shortvec(out: &mut Vec<u8>, mut n: usize) {
    loop {
        let mut b = (n & 0x7f) as u8;
        n >>= 7;
        if n == 0 {
            out.push(b);
            return;
        }
        b |= 0x80;
        out.push(b);
    }
}

/// A compiled message plus room for its signatures.
pub struct Tx {
    pub signers: Vec<Pk>,
    pub sigs: Vec<[u8; 64]>,
    pub message: Vec<u8>,
}

impl Tx {
    /// Order the accounts like Solana does: the fee payer first, then signer+writable, signer,
    /// writable, read-only; each key once with its strongest flags.
    pub fn new(ixs: &[Ix], payer: Pk, blockhash: [u8; 32]) -> Tx {
        let mut keys: Vec<Meta> = vec![ws(payer)];
        let mut add = |m: Meta| {
            if let Some(k) = keys.iter_mut().find(|k| k.key == m.key) {
                k.signer |= m.signer;
                k.writable |= m.writable;
            } else {
                keys.push(m);
            }
        };
        for ix in ixs {
            for a in &ix.accounts {
                add(*a);
            }
            add(r(ix.program));
        }
        let rank = |m: &Meta| match (m.signer, m.writable) {
            (true, true) => 0,
            (true, false) => 1,
            (false, true) => 2,
            (false, false) => 3,
        };
        let payer_meta = keys[0];
        let mut rest: Vec<Meta> = keys[1..].to_vec();
        rest.sort_by_key(rank); // stable: keeps first-seen order inside each group
        let mut keys = vec![payer_meta];
        keys.extend(rest);

        let n_sig = keys.iter().filter(|k| k.signer).count();
        let n_ro_signed = keys.iter().filter(|k| k.signer && !k.writable).count();
        let n_ro_unsigned = keys.iter().filter(|k| !k.signer && !k.writable).count();
        let idx = |k: &Pk| keys.iter().position(|m| m.key == *k).unwrap() as u8;

        let mut m = vec![n_sig as u8, n_ro_signed as u8, n_ro_unsigned as u8];
        shortvec(&mut m, keys.len());
        for k in &keys {
            m.extend_from_slice(&k.key.0);
        }
        m.extend_from_slice(&blockhash);
        shortvec(&mut m, ixs.len());
        for ix in ixs {
            m.push(idx(&ix.program));
            shortvec(&mut m, ix.accounts.len());
            for a in &ix.accounts {
                m.push(idx(&a.key));
            }
            shortvec(&mut m, ix.data.len());
            m.extend_from_slice(&ix.data);
        }
        let signers: Vec<Pk> = keys.iter().filter(|k| k.signer).map(|k| k.key).collect();
        Tx { sigs: vec![[0; 64]; signers.len()], signers, message: m }
    }
    pub fn sign(&mut self, kp: &Keypair) {
        let pk = kp.pubkey();
        if let Some(i) = self.signers.iter().position(|s| *s == pk) {
            self.sigs[i] = kp.sign(&self.message);
        }
    }
    /// put in a signature made elsewhere (the phone wallet)
    pub fn add_signature(&mut self, pk: &Pk, sig: [u8; 64]) {
        if let Some(i) = self.signers.iter().position(|s| s == pk) {
            self.sigs[i] = sig;
        }
    }
    pub fn signature(&self) -> String {
        bs58::encode(self.sigs[0]).into_string()
    }
    pub fn serialize(&self) -> Vec<u8> {
        let mut out = Vec::with_capacity(1 + 64 * self.sigs.len() + self.message.len());
        shortvec(&mut out, self.sigs.len());
        for s in &self.sigs {
            out.extend_from_slice(s);
        }
        out.extend_from_slice(&self.message);
        out
    }
}
