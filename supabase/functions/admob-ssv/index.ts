// يستقبل إشعار Google AdMob (Server-Side Verification) بعد مشاهدة إعلان مكافأة،
// يتحقق من توقيع Google، ثم يسجّل "تذكرة" مكافأة للمستخدم في جدول ad_rewards.
// انشر الدالة مع إيقاف "Verify JWT" (لأن المتصل هو خوادم Google وليس مستخدماً).
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const KEYS_URL = "https://www.gstatic.com/admob/reward/verifier-keys.json";
const UUID = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

let keyCache: { at: number; keys: Record<string, string> } | null = null;

async function googleKeys(force = false): Promise<Record<string, string>> {
  if (!force && keyCache && Date.now() - keyCache.at < 6 * 3600 * 1000) return keyCache.keys;
  const r = await fetch(KEYS_URL);
  if (!r.ok) throw new Error("keys fetch failed");
  const j = await r.json();
  const keys: Record<string, string> = {};
  for (const k of j.keys) keys[String(k.keyId)] = k.base64;
  keyCache = { at: Date.now(), keys };
  return keys;
}

function b64ToBytes(s: string): Uint8Array {
  s = s.replace(/-/g, "+").replace(/_/g, "/");
  while (s.length % 4) s += "=";
  const bin = atob(s);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

// توقيع ECDSA بصيغة DER -> صيغة r||s التي يتوقعها WebCrypto
function derToRaw(der: Uint8Array): Uint8Array {
  let i = 2;
  if (der[1] & 0x80) i += der[1] & 0x7f;
  const read = () => {
    if (der[i] !== 0x02) throw new Error("bad der");
    const len = der[i + 1];
    let v = der.slice(i + 2, i + 2 + len);
    i += 2 + len;
    while (v.length > 32 && v[0] === 0) v = v.slice(1);
    const p = new Uint8Array(32);
    p.set(v, 32 - v.length);
    return p;
  };
  const r = read();
  const s = read();
  const raw = new Uint8Array(64);
  raw.set(r, 0);
  raw.set(s, 32);
  return raw;
}

async function verify(message: string, signature: string, keyId: string): Promise<boolean> {
  let keys = await googleKeys();
  if (!keys[keyId]) keys = await googleKeys(true);
  const spki = keys[keyId];
  if (!spki) return false;
  const key = await crypto.subtle.importKey(
    "spki",
    b64ToBytes(spki),
    { name: "ECDSA", namedCurve: "P-256" },
    false,
    ["verify"],
  );
  return crypto.subtle.verify(
    { name: "ECDSA", hash: "SHA-256" },
    key,
    derToRaw(b64ToBytes(signature)),
    new TextEncoder().encode(message),
  );
}

Deno.serve(async (req) => {
  try {
    const url = new URL(req.url);
    const q = url.search.startsWith("?") ? url.search.slice(1) : url.search;
    const cut = q.indexOf("&signature=");
    if (cut < 0) return new Response("bad request", { status: 400 });
    const message = q.substring(0, cut);
    const signature = url.searchParams.get("signature") ?? "";
    const keyId = url.searchParams.get("key_id") ?? "";
    if (!signature || !keyId) return new Response("bad request", { status: 400 });

    if (!(await verify(message, signature, keyId))) {
      return new Response("invalid signature", { status: 403 });
    }

    const tx = url.searchParams.get("transaction_id") ?? "";
    const uid = url.searchParams.get("user_id") ?? "";
    if (!tx || !UUID.test(uid)) return new Response("ok"); // اختبار من لوحة AdMob: توقيع سليم بلا مستخدم

    const supa = createClient(
      Deno.env.get("SUPABASE_URL")!,
      Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!,
    );
    const { error } = await supa.from("ad_rewards").insert({ transaction_id: tx, user_id: uid });
    // تكرار نفس العملية يُتجاهل (23505)
    if (error && error.code !== "23505") return new Response("db error", { status: 500 });
    return new Response("ok");
  } catch (_e) {
    return new Response("error", { status: 500 });
  }
});
