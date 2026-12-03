// Nimmt Fehlermeldungen und Wünsche angemeldeter Nutzer an, speichert sie und schickt sie dem Betreiber per E-Mail.
// Secrets: RESEND_API_KEY und MELDUNG_AN (Empfänger), freiwillig MELDUNG_VON. Ohne sie wird nur gespeichert.
import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const RESEND_KEY = Deno.env.get("RESEND_API_KEY") ?? "";
const AN = Deno.env.get("MELDUNG_AN") ?? "";
const VON = Deno.env.get("MELDUNG_VON") ?? "Personal Dashboard <onboarding@resend.dev>";
const PRO_TAG = 10;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });

const kurz = (s: unknown) => String(s ?? "").replace(/[\r\n]+/g, " ").slice(0, 80);

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Methode nicht erlaubt" }, 405);

  const { data: { user } } = await createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: req.headers.get("Authorization") ?? "" } },
  }).auth.getUser();
  if (!user) return json({ error: "Bitte melden Sie sich an." }, 401);

  const body = await req.json().catch(() => ({}));
  const art = body.art === "wunsch" ? "wunsch" : "fehler";
  const text = String(body.text ?? "").trim();
  if (text.length < 10 || text.length > 4000) {
    return json({ error: "Bitte schreiben Sie zwischen 10 und 4000 Zeichen." }, 400);
  }

  try {
    const db = createClient(SUPABASE_URL, SERVICE_KEY);
    const seit = new Date(Date.now() - 86_400_000).toISOString();
    const { count, error: zaehlFehler } = await db.from("meldungen")
      .select("id", { count: "exact", head: true }).eq("user_id", user.id).gte("created_at", seit);
    if (zaehlFehler) throw zaehlFehler;
    if ((count ?? 0) >= PRO_TAG) return json({ error: "Für heute sind genug Meldungen eingegangen. Bitte morgen wieder." }, 429);

    const version = kurz(body.version), geraet = kurz(body.geraet);
    const { data: neu, error } = await db.from("meldungen")
      .insert({ user_id: user.id, art, text, version, geraet }).select("id").single();
    if (error) throw error;

    // die Meldung ist gespeichert; scheitert nur die E-Mail, geht sie nicht verloren
    if (RESEND_KEY && AN) {
      const r = await fetch("https://api.resend.com/emails", {
        method: "POST",
        headers: { Authorization: `Bearer ${RESEND_KEY}`, "Content-Type": "application/json" },
        body: JSON.stringify({
          from: VON,
          to: [AN],
          reply_to: user.email,
          subject: `Personal Dashboard: ${art === "wunsch" ? "Wunsch" : "Fehler"} (${version}, ${geraet})`,
          text: `${text}\n\nVon: ${user.email}\nVersion: ${version}\nGerät: ${geraet}`,
        }),
      }).catch((e) => (console.error(e), null));
      if (r?.ok) await db.from("meldungen").update({ gesendet: true }).eq("id", neu.id);
      else if (r) console.error("Resend", r.status, await r.text());
    }
    return json({ ok: true });
  } catch (e) {
    console.error(e);
    return json({ error: "Die Meldung ließ sich nicht speichern. Bitte später erneut versuchen." }, 500);
  }
});
