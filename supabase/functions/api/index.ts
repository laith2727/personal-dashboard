import { createClient } from "npm:@supabase/supabase-js@2";
import * as google from "./google.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const IG_APP_ID = Deno.env.get("IG_APP_ID") ?? "1640924420864156";
const IG_APP_SECRET = Deno.env.get("IG_APP_SECRET")!;
const GROQ_API_KEY = Deno.env.get("GROQ_API_KEY")!;
const GROQ_MODEL = Deno.env.get("GROQ_MODEL") ?? "llama-3.3-70b-versatile";
const GRAPH = "https://graph.instagram.com";
const CALLBACK = `${SUPABASE_URL}/functions/v1/api`;
const WEB_APP_URL = (Deno.env.get("WEB_APP_URL") ?? "").replace(/\/+$/, "");
const SUCCESS_URL = `${WEB_APP_URL}/#/dashboard?status=success`;
const ERROR_URL = `${WEB_APP_URL}/#/dashboard?status=error`;

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "GET, POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: { ...cors, "Content-Type": "application/json" },
  });

const enc = new TextEncoder();

async function hmac(data: string): Promise<string> {
  const key = await crypto.subtle.importKey(
    "raw",
    enc.encode(IG_APP_SECRET),
    { name: "HMAC", hash: "SHA-256" },
    false,
    ["sign"],
  );
  const sig = await crypto.subtle.sign("HMAC", key, enc.encode(data));
  return btoa(String.fromCharCode(...new Uint8Array(sig)))
    .replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
}

async function makeState(userId: string) {
  const payload = `${userId}.${Date.now()}`;
  return `${payload}.${await hmac(payload)}`;
}

async function readState(state: string | null): Promise<string | null> {
  if (!state) return null;
  const i = state.lastIndexOf(".");
  const payload = state.slice(0, i);
  if ((await hmac(payload)) !== state.slice(i + 1)) return null;
  const [userId, ts] = payload.split(".");
  if (Date.now() - Number(ts) > 15 * 60 * 1000) return null;
  return userId;
}

async function graph(path: string, params: Record<string, string>) {
  const res = await fetch(`${GRAPH}${path}?${new URLSearchParams(params)}`);
  const data = await res.json();
  if (!res.ok || data.error) {
    throw new Error(data.error?.message ?? `Graph-Fehler ${res.status}`);
  }
  return data;
}

async function totalValue(metric: string, token: string) {
  const now = Math.floor(Date.now() / 1000);
  try {
    const d = await graph("/v21.0/me/insights", {
      metric,
      period: "day",
      metric_type: "total_value",
      since: String(now - 29 * 86400),
      until: String(now),
      access_token: token,
    });
    return Number(d.data?.[0]?.total_value?.value ?? 0);
  } catch (e) {
    console.error(`insights ${metric}`, e);
    return 0;
  }
}

async function handleCallback(url: URL): Promise<Response> {
  const redirect = (u: string) =>
    new Response(null, { status: 302, headers: { Location: u } });
  try {
    const userId = await readState(url.searchParams.get("state"));
    const code = url.searchParams.get("code");
    if (userId?.startsWith("google:")) {
      return google.handleCallback(userId.slice(7), code);
    }
    if (!userId || !code) return redirect(ERROR_URL);

    const tokenRes = await fetch("https://api.instagram.com/oauth/access_token", {
      method: "POST",
      body: new URLSearchParams({
        client_id: IG_APP_ID,
        client_secret: IG_APP_SECRET,
        grant_type: "authorization_code",
        redirect_uri: CALLBACK,
        code,
      }),
    });
    const short = await tokenRes.json();
    if (!tokenRes.ok || !short.access_token) {
      throw new Error(short.error_message ?? "Token-Austausch fehlgeschlagen");
    }
    const long = await graph("/access_token", {
      grant_type: "ig_exchange_token",
      client_secret: IG_APP_SECRET,
      access_token: short.access_token,
    });
    const token: string = long.access_token;

    const me = await graph("/v21.0/me", {
      fields: "user_id,username,followers_count",
      access_token: token,
    });

    const [reach, interactions] = await Promise.all([
      totalValue("reach", token),
      totalValue("total_interactions", token),
    ]);

    const admin = createClient(SUPABASE_URL, SERVICE_KEY);
    const { error } = await admin.from("instagram_insights").upsert({
      user_id: userId,
      access_token: token,
      insta_username: me.username ?? null,
      follower_count: me.followers_count ?? 0,
      reach_impressions: { reach, interactions, period_days: 30 },
      updated_at: new Date().toISOString(),
    }, { onConflict: "user_id" });
    if (error) throw error;
    return redirect(SUCCESS_URL);
  } catch (e) {
    console.error(e);
    return redirect(ERROR_URL);
  }
}

async function authUser(req: Request) {
  const auth = req.headers.get("Authorization");
  if (!auth) return null;
  const client = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: auth } },
  });
  const { data } = await client.auth.getUser();
  return data.user;
}

async function aiChat(body: any) {
  const message = String(body.message ?? "").slice(0, 4000);
  if (!message) return json({ error: "Nachricht fehlt" }, 400);
  const groqKey = (GROQ_API_KEY ?? "").trim();
  if (!/^[\x21-\x7E]+$/.test(groqKey)) {
    return json({
      error: "Groq-Key fehlt oder enthält ungültige Zeichen (Secret GROQ_API_KEY neu setzen)",
    }, 500);
  }
  const ctx = body.context;
  const system = "Du bist ein hilfreicher Social-Media-Coach für Foto- und " +
    "Videografen. Antworte auf Deutsch, konkret und knapp und sprich den Nutzer " +
    "förmlich mit \"Sie\" an. Schreibe reinen " +
    "Text ohne Markdown: keine Sternchen, keine Tabellen, keine Formeln, " +
    "keine Überschriften mit #. Für Listen nutze Zeilen mit '- ' oder Nummern. " +
    "Nenne nur die gegebenen Zahlen und rechne keine eigenen Kennzahlen aus." +
    (ctx
      ? ` Aktuelle Instagram-Insights des Nutzers (letzte 30 Tage): ${JSON.stringify(ctx)}`
      : "");
  const history = Array.isArray(body.history) ? body.history.slice(-12) : [];
  const messages = [
    { role: "system", content: system },
    ...history
      .filter((m: any) =>
        ["user", "assistant"].includes(m?.role) && typeof m?.content === "string"
      )
      .map((m: any) => ({ role: m.role, content: m.content.slice(0, 4000) })),
    { role: "user", content: message },
  ];
  const call = async (model: string) => {
    const res = await fetch("https://api.groq.com/openai/v1/chat/completions", {
      method: "POST",
      headers: {
        Authorization: `Bearer ${groqKey}`,
        "Content-Type": "application/json",
      },
      body: JSON.stringify({ model, messages, temperature: 0.6 }),
    });
    return { res, data: await res.json() };
  };

  let { res, data } = await call(GROQ_MODEL);
  if (!res.ok && /does not exist|not found|decommission/i.test(data.error?.message ?? "")) {
    const list = await fetch("https://api.groq.com/openai/v1/models", {
      headers: { Authorization: `Bearer ${groqKey}` },
    });
    const ids: string[] = list.ok
      ? ((await list.json()).data ?? []).map((m: any) => String(m.id))
      : [];
    const chat = ids.filter((id) => !/whisper|tts|guard|embed|orpheus/i.test(id));
    const alt = chat.find((id) => /llama.*70b/i.test(id)) ??
      chat.find((id) => /llama/i.test(id)) ?? chat[0];
    if (alt && alt !== GROQ_MODEL) {
      console.log(`Fallback-Modell: ${alt}`);
      ({ res, data } = await call(alt));
    }
    if (!res.ok) {
      return json({
        error: `${data.error?.message ?? "Groq-Fehler"} Verfügbare Modelle: ${chat.join(", ")}`,
      }, 502);
    }
  }
  if (!res.ok) return json({ error: data.error?.message ?? "Groq-Fehler" }, 502);
  return json({ reply: data.choices?.[0]?.message?.content ?? "" });
}

const icsEscape = (s: string) =>
  s.replace(/\\/g, "\\\\").replace(/;/g, "\\;").replace(/,/g, "\\,")
    .replace(/\r?\n/g, "\\n");

const icsFold = (line: string) => {
  const out: string[] = [];
  let rest = line;
  while (rest.length > 73) {
    out.push(rest.slice(0, 73));
    rest = " " + rest.slice(73);
  }
  out.push(rest);
  return out.join("\r\n");
};

const icsStamp = (d: Date) =>
  d.toISOString().replace(/[-:]/g, "").replace(/\.\d{3}/, "");

async function handleFeed(token: string): Promise<Response> {
  const admin = createClient(SUPABASE_URL, SERVICE_KEY);
  const { data: feed } = await admin.from("kalender_feeds").select("user_id")
    .eq("token", token).maybeSingle();
  if (!feed) return new Response("Not found", { status: 404 });

  const [kal, proj] = await Promise.all([
    admin.from("kalender").select("id,typ,titel,datum_zeit,erledigt,ende,ganztaegig,ort,notizen")
      .eq("user_id", feed.user_id),
    admin.from("projekte").select("id,titel,deadline")
      .eq("user_id", feed.user_id).not("deadline", "is", null),
  ]);

  const now = icsStamp(new Date());
  const lines = [
    "BEGIN:VCALENDAR",
    "VERSION:2.0",
    "PRODID:-//Personal Dashboard//DE",
    "CALSCALE:GREGORIAN",
    "METHOD:PUBLISH",
    "X-WR-CALNAME:Personal Dashboard",
    "X-PUBLISHED-TTL:PT1H",
    "REFRESH-INTERVAL;VALUE=DURATION:PT1H",
  ];
  for (const k of kal.data ?? []) {
    const start = new Date(k.datum_zeit);
    const prefix = k.typ === "task" ? (k.erledigt ? "✓ " : "☐ ") : "";
    const ev = [
      "BEGIN:VEVENT",
      `UID:${k.id}@personaldashboard`,
      `DTSTAMP:${now}`,
    ];
    if (k.ganztaegig) {
      const last = k.ende ? new Date(k.ende) : start;
      const next = new Date(Date.UTC(last.getUTCFullYear(), last.getUTCMonth(), last.getUTCDate() + 1));
      ev.push(
        `DTSTART;VALUE=DATE:${icsStamp(start).slice(0, 8)}`,
        `DTEND;VALUE=DATE:${icsStamp(next).slice(0, 8)}`,
      );
    } else {
      const end = k.ende ? new Date(k.ende) : new Date(start.getTime() + 60 * 60 * 1000);
      ev.push(`DTSTART:${icsStamp(start)}`, `DTEND:${icsStamp(end)}`);
    }
    ev.push(`SUMMARY:${icsEscape(prefix + k.titel)}`);
    if (k.ort) ev.push(`LOCATION:${icsEscape(k.ort)}`);
    if (k.notizen) ev.push(`DESCRIPTION:${icsEscape(k.notizen)}`);
    ev.push("END:VEVENT");
    lines.push(...ev);
  }
  for (const p of proj.data ?? []) {
    const d = String(p.deadline).replaceAll("-", "");
    const next = new Date(String(p.deadline) + "T00:00:00Z");
    next.setUTCDate(next.getUTCDate() + 1);
    lines.push(
      "BEGIN:VEVENT",
      `UID:deadline-${p.id}@personaldashboard`,
      `DTSTAMP:${now}`,
      `DTSTART;VALUE=DATE:${d}`,
      `DTEND;VALUE=DATE:${icsStamp(next).slice(0, 8)}`,
      `SUMMARY:${icsEscape("Deadline: " + p.titel)}`,
      "END:VEVENT",
    );
  }
  lines.push("END:VCALENDAR");
  return new Response(lines.map(icsFold).join("\r\n") + "\r\n", {
    headers: {
      ...cors,
      "Content-Type": "text/calendar; charset=utf-8",
      "Cache-Control": "no-cache",
    },
  });
}

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const url = new URL(req.url);

  if (req.method === "GET") {
    const feed = url.searchParams.get("feed");
    if (feed) return handleFeed(feed);
    return handleCallback(url);
  }
  if (req.method !== "POST") return json({ error: "Methode nicht erlaubt" }, 405);

  const user = await authUser(req);
  if (!user) return json({ error: "Nicht angemeldet" }, 401);

  let body: any;
  try {
    body = await req.json();
  } catch {
    return json({ error: "Ungültiges JSON" }, 400);
  }

  try {
    switch (body.action) {
      case "meta_oauth_start": {
        const params = new URLSearchParams({
          client_id: IG_APP_ID,
          redirect_uri: CALLBACK,
          state: await makeState(user.id),
          response_type: "code",
          scope: "instagram_business_basic,instagram_business_manage_insights,instagram_business_content_publish",
        });
        return json({ url: `https://www.instagram.com/oauth/authorize?${params}` });
      }
      case "google_oauth_start":
        return json({ url: google.authUrl(await makeState(`google:${user.id}`)) });
      case "google_sync":
        return json(await google.sync(user.id));
      case "google_delete_event":
        await google.deleteEvent(user.id, String(body.event_id ?? ""));
        return json({ ok: true });
      case "google_disconnect":
        await google.disconnect(user.id);
        return json({ ok: true });
      case "ai_chat": {
        const { error: limitError } = await createClient(SUPABASE_URL, SERVICE_KEY)
          .rpc("bump_ki_usage", { p_user: user.id });
        if (limitError) {
          const limit = limitError.message.includes("LIMIT:");
          return json({
            error: limit
              ? "Tageslimit für KI-Nachrichten erreicht. Mit Pro gibt es deutlich mehr."
              : limitError.message,
          }, limit ? 429 : 500);
        }
        return await aiChat(body);
      }
      default:
        return json({ error: "Unbekannte Aktion" }, 400);
    }
  } catch (e) {
    console.error(e);
    return json({ error: (e as Error).message }, 500);
  }
});
