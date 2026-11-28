// BLACKOUT's Worker: serves the built app (assets) plus a small API:
//   /api/friends/*   friends-only staked tables (a soft lock the site enforces)
//   POST /api/seen   anonymous play counter; GET /api/stats (admin) adds it up

interface Env {
  CLAIMS: KVNamespace;
  ADMIN_TOKEN: string;
}
// minimal types for the parts of the Workers runtime used here
interface KVNamespace {
  get(key: string): Promise<string | null>;
  put(key: string, value: string): Promise<void>;
  list(opts: { prefix?: string; cursor?: string }): Promise<{ keys: { name: string }[]; list_complete: boolean; cursor?: string }>;
}

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { "content-type": "application/json", "cache-control": "no-store" } });

const isAdmin = (req: Request, env: Env) => !!env.ADMIN_TOKEN && req.headers.get("authorization") === `Bearer ${env.ADMIN_TOKEN}`;

// ---- anonymous play counter: a night started by a browser's random session key (never a wallet).
// The key is hashed here; KV keeps one record per player: the first day, the last day and how many
// different days they played. /api/stats (admin) adds them up.
type Seen = { first: number; last: number; days: number; nights: number };
const utcDay = (t = Date.now()) => Math.floor(t / 86_400_000);
async function hashKey(key: string) {
  const d = new Uint8Array(await crypto.subtle.digest("SHA-256", new TextEncoder().encode("blackout-seen:" + key)));
  return Array.from(d.slice(0, 12), (b) => b.toString(16).padStart(2, "0")).join("");
}

// ---- friends-only staked tables (a soft lock: the site and app enforce it, the program doesn't).
// Tapping a staked table reserves it for a fresh code; only people with that code are let in by the
// site. The reservation lapses after RESV_SECS without a keep-alive, or is released when the night
// ends, so an unused table is always free again.
// Held only while someone with the code has the table open: their page renews it every 30 s.
// Leaving releases it at once; a page that vanishes (crash, no network) lets it lapse in 75 s.
const RESV_SECS = 75;
const RESV_IDLE_SECS = 75;
type Resv = { room: number; code: number; at: number; here?: Record<string, number> }; // here: page id -> last seen (ms)
const netOf = (v: unknown) => (v === "mainnet" ? "mainnet" : "devnet");
const resvKey = (net: string, room: number) => `resv:${net}:${room}`;
const codeKey = (net: string, code: number) => `fcode:${net}:${code}`;
const newCode = () => 1 + (crypto.getRandomValues(new Uint32Array(1))[0] % 0x3ffffffe); // 30 bits, never 0

async function api(req: Request, env: Env, url: URL): Promise<Response> {
  if (url.pathname.startsWith("/api/friends/")) {
    const b = req.method === "POST" ? ((await req.json().catch(() => ({}))) as { room?: number; code?: number; net?: string; rooms?: number[] }) : {};
    const net = netOf(b.net ?? url.searchParams.get("net"));
    const op = url.pathname.slice("/api/friends/".length);
    if (op === "status" && req.method === "GET") {
      // which of these tables are reserved right now (never the codes)
      const rooms = (url.searchParams.get("rooms") ?? "").split(",").map(Number).filter((n) => Number.isInteger(n) && n > 0 && n < 1000).slice(0, 20);
      const out: Record<number, boolean> = {};
      for (const r of rooms) out[r] = !!(await env.CLAIMS.get(resvKey(net, r)));
      return json({ reserved: out });
    }
    const room = Number(b.room);
    const code = Number(b.code);
    const viewer = String((b as { viewer?: string }).viewer ?? "").slice(0, 40);
    if (op === "reserve" && req.method === "POST") {
      if (!Number.isInteger(room) || room <= 0 || room > 1000) return json({ error: "bad room" }, 400);
      if (await env.CLAIMS.get(resvKey(net, room))) return json({ error: "busy" }, 409);
      const r: Resv = { room, code: newCode(), at: Date.now(), here: viewer ? { [viewer]: Date.now() } : {} };
      await env.CLAIMS.put(resvKey(net, room), JSON.stringify(r), { expirationTtl: RESV_IDLE_SECS });
      await env.CLAIMS.put(codeKey(net, r.code), String(room), { expirationTtl: RESV_IDLE_SECS });
      return json({ room, code: r.code });
    }
    if (op === "lookup" && req.method === "POST") {
      const v = Number.isInteger(code) && code > 0 ? await env.CLAIMS.get(codeKey(net, code)) : null;
      return v ? json({ room: Number(v) }) : json({ error: "no such code" }, 404);
    }
    if ((op === "keep" || op === "release") && req.method === "POST") {
      const v = await env.CLAIMS.get(resvKey(net, room));
      if (!v) return json({ ok: false, gone: true });
      const r = JSON.parse(v) as Resv;
      if (r.code !== code) return json({ error: "wrong code" }, 403);
      // who has the table open: each page renews itself; a page gone quiet for RESV_SECS drops off
      const now = Date.now();
      const here: Record<string, number> = {};
      for (const [k, t] of Object.entries(r.here ?? {})) if (now - t < RESV_SECS * 1000) here[k] = t;
      if (op === "keep" && viewer) here[viewer] = now;
      if (op === "release" && viewer) delete here[viewer];
      // the last one out (or a release without a page id) frees the table
      if (op === "release" && (!viewer || Object.keys(here).length === 0)) {
        await env.CLAIMS.delete(resvKey(net, room));
        await env.CLAIMS.delete(codeKey(net, code));
        return json({ ok: true, freed: true });
      }
      r.here = here;
      await env.CLAIMS.put(resvKey(net, room), JSON.stringify(r), { expirationTtl: RESV_SECS });
      await env.CLAIMS.put(codeKey(net, code), String(room), { expirationTtl: RESV_SECS });
      return json({ ok: true, here: Object.keys(here).length });
    }
    return json({ error: "not found" }, 404);
  }
  if (url.pathname === "/api/seen" && req.method === "POST") {
    const b = (await req.json().catch(() => null)) as { key?: string; net?: string } | null;
    const key = String(b?.key ?? "");
    if (!/^[1-9A-HJ-NP-Za-km-z]{32,44}$/.test(key)) return json({ ok: false }, 400);
    const net = b?.net === "devnet" ? "devnet" : "mainnet";
    const k = `seen:${net}:${await hashKey(key)}`;
    const today = utcDay();
    const prev = await env.CLAIMS.get(k);
    const s: Seen = prev ? JSON.parse(prev) : { first: today, last: today, days: 1, nights: 0 };
    if (prev && s.last !== today) {
      s.days += 1;
      s.last = today;
    }
    s.nights += 1;
    await env.CLAIMS.put(k, JSON.stringify(s));
    return json({ ok: true });
  }
  if (url.pathname === "/api/stats" && req.method === "GET") {
    if (!isAdmin(req, env)) return json({ error: "unauthorized" }, 401);
    const net = url.searchParams.get("net") === "devnet" ? "devnet" : "mainnet";
    const today = utcDay();
    const out = { net, players: 0, returning: 0, nights: 0, today: 0, last7: 0, byFirstDay: {} as Record<string, number> };
    let cursor: string | undefined;
    do {
      const page = await env.CLAIMS.list({ prefix: `seen:${net}:`, cursor });
      for (const key of page.keys) {
        const v = await env.CLAIMS.get(key.name);
        if (!v) continue;
        const s = JSON.parse(v) as Seen;
        out.players++;
        out.nights += s.nights;
        if (s.days >= 2) out.returning++;
        if (s.last === today) out.today++;
        if (today - s.last < 7) out.last7++;
        const d = new Date(s.first * 86_400_000).toISOString().slice(0, 10);
        out.byFirstDay[d] = (out.byFirstDay[d] ?? 0) + 1;
      }
      cursor = page.list_complete ? undefined : page.cursor;
    } while (cursor);
    return json(out);
  }
  return json({ error: "not found" }, 404);
}

export default {
  async fetch(req: Request, env: Env & { ASSETS: { fetch(r: Request): Promise<Response> } }): Promise<Response> {
    const url = new URL(req.url);
    if (url.pathname.startsWith("/api/")) return api(req, env, url);
    return env.ASSETS.fetch(req);
  },
};
