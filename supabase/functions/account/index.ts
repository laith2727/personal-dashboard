import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const STRIPE_KEY = Deno.env.get("STRIPE_SECRET_KEY") ?? "";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const admin = () => createClient(SUPABASE_URL, SERVICE_KEY);

async function authUser(req: Request) {
  const auth = req.headers.get("Authorization");
  if (!auth) return null;
  const client = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: auth } },
  });
  const { data } = await client.auth.getUser();
  return data.user;
}

// Tabellen mit Nutzerdaten; sensible Spalten (Tokens) werden nicht exportiert.
const TABELLEN: Record<string, string> = {
  profiles:
    "user_id,plan,firmenname,inhaber,adresse,plz_ort,steuernummer,ust_id,iban,bic,email,telefon,kleinunternehmer,rechnungs_prefix,vorname,nachname,taetigkeit,eingerichtet,created_at",
  kunden: "*",
  projekte: "*",
  kalender: "*",
  finanzen: "*",
  dokumente: "*",
  equipment: "*",
  zeiten: "*",
  locations: "*",
  vertraege: "*",
  social_posts: "*",
  social_tagesstand: "*",
  social_publikum: "*",
  content_plan: "*",
  extras: "*",
  ki_chats: "*",
  ki_nachrichten: "*",
  konto_daten: "*",
  meldungen: "*",
  kundenlinks: "*",
  instagram_insights:
    "user_id,insta_username,follower_count,reach_impressions,updated_at",
  google_verbindungen: "user_id,google_email,calendar_id,last_sync,created_at",
};

async function exportData(userId: string) {
  const db = admin();
  const out: Record<string, unknown> = {
    exportiert_am: new Date().toISOString(),
    user_id: userId,
  };
  for (const [table, cols] of Object.entries(TABELLEN)) {
    const { data, error } = await db.from(table).select(cols).eq("user_id", userId);
    if (error) throw new Error(`${table}: ${error.message}`);
    out[table] = data;
  }
  return out;
}

async function deleteAccount(userId: string) {
  const db = admin();

  // Google-Zugriff widerrufen (best effort)
  const { data: g } = await db.from("google_verbindungen")
    .select("refresh_token").eq("user_id", userId).maybeSingle();
  if (g?.refresh_token) {
    await fetch(
      `https://oauth2.googleapis.com/revoke?token=${encodeURIComponent(g.refresh_token)}`,
      { method: "POST" },
    ).catch(() => {});
  }

  // Laufendes Stripe-Abo beenden (best effort)
  if (STRIPE_KEY) {
    const { data: p } = await db.from("profiles")
      .select("stripe_subscription_id").eq("user_id", userId).maybeSingle();
    if (p?.stripe_subscription_id) {
      await fetch(
        `https://api.stripe.com/v1/subscriptions/${encodeURIComponent(p.stripe_subscription_id)}`,
        { method: "DELETE", headers: { Authorization: `Bearer ${STRIPE_KEY}` } },
      ).catch(() => {});
    }
  }

  // Hochgeladene Medien entfernen (Dateien hängen nicht am Auth-Nutzer)
  const { data: dateien } = await db.storage.from("content-medien").list(userId, { limit: 1000 });
  if (dateien?.length) {
    await db.storage.from("content-medien").remove(dateien.map((f) => `${userId}/${f.name}`)).catch(() => {});
  }

  // Konto löschen: alle Tabellen hängen per ON DELETE CASCADE am Auth-Nutzer.
  const { error } = await db.auth.admin.deleteUser(userId);
  if (error) throw error;
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Methode nicht erlaubt" }, 405);

  const user = await authUser(req);
  if (!user) return json({ error: "Nicht angemeldet" }, 401);

  let body: any = {};
  try {
    body = await req.json();
  } catch { /* leer */ }

  try {
    if (body.action === "export") return json(await exportData(user.id));
    if (body.action === "delete") {
      if (body.confirm !== "LÖSCHEN") {
        return json({ error: "Bestätigung fehlt" }, 400);
      }
      await deleteAccount(user.id);
      return json({ ok: true });
    }
    return json({ error: "Unbekannte Aktion" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: (e as Error).message }, 500);
  }
});
