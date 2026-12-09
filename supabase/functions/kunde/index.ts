// Öffentliche Seite eines Kundenlinks: liest und beantwortet genau die Zeile, deren Kennung der Aufrufer kennt.
// Ohne Anmeldung (verify_jwt = false); die Kennung ist das Geheimnis.
import { createClient } from "npm:@supabase/supabase-js@2";
import { pruefeAntwort } from "./pruefen.ts";

const db = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!);

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json", "Cache-Control": "no-store" } });

const WEG = "Dieser Link ist nicht mehr gültig. Bitte fragen Sie den Absender nach einem neuen.";

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Methode nicht erlaubt" }, 405);
  try {
    const roh = await req.text();
    if (roh.length > 800_000) return json({ error: "Die Eingabe ist zu groß." }, 413);
    const { t, antwort } = JSON.parse(roh);
    if (typeof t !== "string" || !/^[A-Za-z0-9]{10,40}$/.test(t)) return json({ error: WEG }, 404);

    const { data, error } = await db.from("kundenlinks").select("art,inhalt,beantwortet_at,laeuft_ab").eq("id", t).maybeSingle();
    if (error) throw error;
    if (!data || (data.laeuft_ab && new Date(data.laeuft_ab) < new Date())) return json({ error: WEG }, 404);

    if (antwort === undefined) {
      if (data.beantwortet_at) return json({ art: data.art, beantwortet: true });
      // der Stand der Rechnung ist nur für die App bestimmt
      const { stand: _, ...inhalt } = data.inhalt;
      return json({ art: data.art, inhalt });
    }

    const sauber = pruefeAntwort(data.art, antwort);
    if (typeof sauber === "string") return json({ error: sauber }, 400);
    // nur die erste Antwort zählt, auch wenn zwei gleichzeitig eintreffen
    const { data: neu, error: fehler } = await db.from("kundenlinks")
      .update({ antwort: sauber, beantwortet_at: new Date().toISOString() })
      .eq("id", t).is("beantwortet_at", null).select("id");
    if (fehler) throw fehler;
    if (!neu?.length) return json({ error: "Dieser Link wurde bereits beantwortet." }, 409);
    return json({ ok: true });
  } catch (e) {
    if (e instanceof SyntaxError) return json({ error: "Ungültige Anfrage." }, 400);
    console.error(e);
    return json({ error: "Das hat nicht geklappt. Bitte versuchen Sie es später erneut." }, 500);
  }
});
