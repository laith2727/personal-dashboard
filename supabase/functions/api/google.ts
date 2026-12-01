import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const CLIENT_ID = Deno.env.get("GOOGLE_CLIENT_ID") ?? "";
const CLIENT_SECRET = Deno.env.get("GOOGLE_CLIENT_SECRET") ?? "";
const WEB_APP_URL = (Deno.env.get("WEB_APP_URL") ?? "").replace(/\/+$/, "");

// Rückweg über die eigene Domain (statische Seite /oauth/google.html leitet an die Funktion weiter)
export const GOOGLE_CALLBACK = `${WEB_APP_URL}/oauth/google.html`;
const admin = () => createClient(SUPABASE_URL, SERVICE_KEY);

const redirectTo = (status: string) =>
  new Response(null, {
    status: 302,
    headers: { Location: `${WEB_APP_URL}/#/calendar?google=${status}` },
  });

export function authUrl(state: string): string {
  if (!CLIENT_ID || !CLIENT_SECRET) {
    throw new Error("Google ist noch nicht eingerichtet (GOOGLE_CLIENT_ID/SECRET fehlen)");
  }
  const p = new URLSearchParams({
    client_id: CLIENT_ID,
    redirect_uri: GOOGLE_CALLBACK,
    response_type: "code",
    scope: "https://www.googleapis.com/auth/calendar.events https://www.googleapis.com/auth/gmail.send openid email",
    access_type: "offline",
    prompt: "consent",
    state,
  });
  return `https://accounts.google.com/o/oauth2/v2/auth?${p}`;
}

function emailFromIdToken(idToken?: string): string | null {
  try {
    const part = idToken!.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
    return JSON.parse(atob(part)).email ?? null;
  } catch {
    return null;
  }
}

export async function handleCallback(
  userId: string,
  code: string | null,
): Promise<Response> {
  if (!code) return redirectTo("error");
  try {
    const res = await fetch("https://oauth2.googleapis.com/token", {
      method: "POST",
      body: new URLSearchParams({
        code,
        client_id: CLIENT_ID,
        client_secret: CLIENT_SECRET,
        redirect_uri: GOOGLE_CALLBACK,
        grant_type: "authorization_code",
      }),
    });
    const t = await res.json();
    if (!res.ok || !t.refresh_token) {
      throw new Error(t.error_description ?? "Kein Refresh-Token erhalten");
    }
    const { error } = await admin().from("google_verbindungen").upsert({
      user_id: userId,
      refresh_token: t.refresh_token,
      google_email: emailFromIdToken(t.id_token),
      last_sync: null,
    }, { onConflict: "user_id" });
    if (error) throw error;
    return redirectTo("success");
  } catch (e) {
    console.error("google callback", e);
    return redirectTo("error");
  }
}

async function connection(userId: string) {
  const { data } = await admin().from("google_verbindungen").select("*")
    .eq("user_id", userId).maybeSingle();
  if (!data) throw new Error("Google ist nicht verbunden");
  return data;
}

async function accessToken(userId: string, refreshToken: string) {
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET,
      refresh_token: refreshToken,
      grant_type: "refresh_token",
    }),
  });
  const t = await res.json();
  if (!res.ok || !t.access_token) {
    if (t.error === "invalid_grant") {
      await admin().from("google_verbindungen").delete().eq("user_id", userId);
      throw new Error("Google-Verbindung abgelaufen, bitte neu verbinden");
    }
    throw new Error(t.error_description ?? "Google-Token-Fehler");
  }
  return t.access_token as string;
}

const eventsUrl = (calId: string) =>
  `https://www.googleapis.com/calendar/v3/calendars/${encodeURIComponent(calId)}/events`;

export async function sync(userId: string) {
  const db = admin();
  const conn = await connection(userId);
  const at = await accessToken(userId, conn.refresh_token);
  const headers = { Authorization: `Bearer ${at}`, "Content-Type": "application/json" };
  const base = eventsUrl(conn.calendar_id ?? "primary");

  const { data: rows, error } = await db.from("kalender")
    .select("id,typ,titel,datum_zeit,erledigt,ende,ganztaegig,ort,notizen,google_event_id,google_updated,updated_at")
    .eq("user_id", userId);
  if (error) throw error;
  const local = rows ?? [];

  let pushed = 0, pulled = 0, deleted = 0;

  // 1) lokal -> Google (Aufgaben als Termin mit Präfix „☐ “ bzw. „✓ “)
  for (const r of local) {
    const startD = new Date(r.datum_zeit);
    const endD = r.ende ? new Date(r.ende) : null;
    const summary = r.typ === "task"
      ? `${r.erledigt ? "✓" : "☐"} ${r.titel}`
      : r.titel;
    const dayAfter = (d: Date) =>
      new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate() + 1))
        .toISOString().slice(0, 10);
    const body = JSON.stringify({
      summary,
      location: r.ort ?? "",
      description: r.notizen ?? "",
      start: r.ganztaegig
        ? { date: startD.toISOString().slice(0, 10), dateTime: null }
        : { dateTime: startD.toISOString(), date: null },
      end: r.ganztaegig
        ? { date: dayAfter(endD ?? startD), dateTime: null }
        : {
          dateTime: (endD ?? new Date(startD.getTime() + 3600_000)).toISOString(),
          date: null,
        },
    });
    if (!r.google_event_id) {
      const res = await fetch(base, { method: "POST", headers, body });
      const ev = await res.json();
      if (!res.ok) throw new Error(ev.error?.message ?? "Google-Fehler beim Anlegen");
      await db.from("kalender")
        .update({ google_event_id: ev.id, google_updated: ev.updated })
        .eq("id", r.id);
      r.google_event_id = ev.id;
      r.google_updated = ev.updated;
      pushed++;
    } else if (
      r.google_updated &&
      new Date(r.updated_at).getTime() > new Date(r.google_updated).getTime() + 2000
    ) {
      const res = await fetch(`${base}/${encodeURIComponent(r.google_event_id)}`, {
        method: "PATCH",
        headers,
        body,
      });
      const ev = await res.json();
      if (res.status === 404 || res.status === 410) {
        await db.from("kalender").delete().eq("id", r.id);
        deleted++;
        continue;
      }
      if (!res.ok) throw new Error(ev.error?.message ?? "Google-Fehler beim Ändern");
      await db.from("kalender").update({ google_updated: ev.updated }).eq("id", r.id);
      r.google_updated = ev.updated;
      pushed++;
    }
  }

  // 2) Google -> lokal
  const byGoogle = new Map(
    local.filter((x) => x.google_event_id).map((x) => [x.google_event_id, x]),
  );
  const now = Date.now();
  let pageToken: string | undefined;
  const inserts: Record<string, unknown>[] = [];
  do {
    const p = new URLSearchParams({
      singleEvents: "true",
      showDeleted: "true",
      maxResults: "250",
      timeMin: new Date(now - 60 * 86400_000).toISOString(),
      timeMax: new Date(now + 365 * 86400_000).toISOString(),
    });
    if (conn.last_sync) {
      p.set("updatedMin", new Date(new Date(conn.last_sync).getTime() - 60_000).toISOString());
    }
    if (pageToken) p.set("pageToken", pageToken);
    const res = await fetch(`${base}?${p}`, { headers });
    const page = await res.json();
    if (!res.ok) throw new Error(page.error?.message ?? "Google-Fehler beim Lesen");

    for (const ev of page.items ?? []) {
      const existing = byGoogle.get(ev.id);
      if (ev.status === "cancelled") {
        if (existing) {
          await db.from("kalender").delete().eq("id", existing.id);
          deleted++;
        }
        continue;
      }
      const startRaw = ev.start?.dateTime ?? (ev.start?.date ? `${ev.start.date}T00:00:00Z` : null);
      if (!startRaw) continue;
      let titel = ev.summary ?? "(ohne Titel)";
      const datum = new Date(startRaw).toISOString();
      const ganztaegig = !!ev.start?.date;
      let ende: string | null = null;
      if (ganztaegig && ev.end?.date) {
        const e = new Date(`${ev.end.date}T00:00:00Z`);
        e.setUTCDate(e.getUTCDate() - 1);
        ende = e.toISOString();
      } else if (ev.end?.dateTime) {
        ende = new Date(ev.end.dateTime).toISOString();
      }
      const ort: string | null = ev.location ? String(ev.location) : null;
      const notizen: string | null = ev.description ? String(ev.description) : null;
      let erledigt: boolean | undefined;
      if (existing?.typ === "task") {
        const m = /^([✓☐])\s*(.*)$/s.exec(titel);
        if (m) {
          erledigt = m[1] === "✓";
          titel = m[2];
        }
      }
      if (existing) {
        const googleNewer = !existing.google_updated ||
          new Date(ev.updated).getTime() > new Date(existing.google_updated).getTime();
        const localNewer = existing.google_updated &&
          new Date(existing.updated_at).getTime() >
            new Date(existing.google_updated).getTime() + 2000;
        if (googleNewer && !localNewer) {
          await db.from("kalender")
            .update({
              titel,
              datum_zeit: datum,
              ende,
              ganztaegig,
              ort,
              notizen,
              google_updated: ev.updated,
              ...(erledigt === undefined ? {} : { erledigt }),
            })
            .eq("id", existing.id);
          pulled++;
        }
      } else {
        inserts.push({
          user_id: userId,
          typ: "event",
          titel,
          datum_zeit: datum,
          ende,
          ganztaegig,
          ort,
          notizen,
          google_event_id: ev.id,
          google_updated: ev.updated,
        });
      }
    }
    pageToken = page.nextPageToken;
  } while (pageToken);

  if (inserts.length) {
    const { data: known } = await db.from("kalender").select("google_event_id")
      .eq("user_id", userId)
      .in("google_event_id", inserts.map((i) => i.google_event_id as string));
    const have = new Set((known ?? []).map((k) => k.google_event_id));
    const fresh = inserts.filter((i) => !have.has(i.google_event_id as string));
    if (fresh.length) {
      const { error: e } = await db.from("kalender").insert(fresh);
      if (e) throw e;
      pulled += fresh.length;
    }
  }

  await db.from("google_verbindungen")
    .update({ last_sync: new Date().toISOString() }).eq("user_id", userId);
  return { pushed, pulled, deleted };
}

export async function deleteEvent(userId: string, eventId: string) {
  const conn = await connection(userId);
  const at = await accessToken(userId, conn.refresh_token);
  const res = await fetch(
    `${eventsUrl(conn.calendar_id ?? "primary")}/${encodeURIComponent(eventId)}`,
    { method: "DELETE", headers: { Authorization: `Bearer ${at}` } },
  );
  if (!res.ok && res.status !== 404 && res.status !== 410) {
    throw new Error("Google-Fehler beim Löschen");
  }
}

export async function disconnect(userId: string) {
  const { data } = await admin().from("google_verbindungen")
    .select("refresh_token").eq("user_id", userId).maybeSingle();
  if (data?.refresh_token) {
    await fetch(
      `https://oauth2.googleapis.com/revoke?token=${encodeURIComponent(data.refresh_token)}`,
      { method: "POST" },
    ).catch(() => {});
  }
  await admin().from("google_verbindungen").delete().eq("user_id", userId);
}
