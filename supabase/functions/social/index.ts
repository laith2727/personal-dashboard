import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const GRAPH = "https://graph.instagram.com";
const V = "v21.0";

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

async function ig(path: string, token: string, params: Record<string, string> = {}) {
  const url = `${GRAPH}${path}?${new URLSearchParams({ ...params, access_token: token })}`;
  const res = await fetch(url);
  const data = await res.json();
  if (!res.ok || data.error) {
    throw new Error(data.error?.message ?? `Instagram-Fehler ${res.status}`);
  }
  return data;
}

const num = (v: unknown) => (typeof v === "number" ? Math.round(v) : null);

function hashtags(caption: string | null): string[] {
  if (!caption) return [];
  const found = caption.match(/#[\p{L}\p{N}_]+/gu) ?? [];
  return [...new Set(found.map((h) => h.toLowerCase()))];
}

function typOf(m: any): string {
  if (m.media_product_type === "STORY") return "story";
  if (m.media_product_type === "REELS") return "reel";
  if (m.media_type === "CAROUSEL_ALBUM") return "karussell";
  if (m.media_type === "IMAGE") return "foto";
  if (m.media_type === "VIDEO") return "video";
  return "sonstige";
}

async function mediaInsights(id: string, typ: string, token: string) {
  const sets = typ === "reel"
    ? [
      "reach,saved,shares,likes,comments,views,total_interactions,ig_reels_avg_watch_time",
      "reach,saved,shares,likes,comments,views,total_interactions",
    ]
    : [
      "reach,saved,shares,likes,comments,views,total_interactions",
      "reach,saved,likes,comments",
    ];
  for (const metric of sets) {
    try {
      const d = await ig(`/${V}/${id}/insights`, token, { metric });
      const out: Record<string, number> = {};
      for (const m of d.data ?? []) {
        out[m.name] = m.values?.[0]?.value ?? m.total_value?.value;
      }
      return out;
    } catch {
      // nächste, kleinere Metrikliste versuchen
    }
  }
  return {} as Record<string, number>;
}

async function inBatches<T, R>(items: T[], size: number, fn: (x: T) => Promise<R>) {
  const out: R[] = [];
  for (let i = 0; i < items.length; i += size) {
    out.push(...await Promise.all(items.slice(i, i + size).map(fn)));
  }
  return out;
}

async function syncInstagram(userId: string) {
  const db = admin();
  const { data: row } = await db.from("instagram_insights")
    .select("access_token,token_erneuert_am").eq("user_id", userId).maybeSingle();
  if (!row?.access_token) throw new Error("Instagram ist nicht verbunden");
  // Schutz vor Dauerklicks: höchstens alle 10 Minuten abrufen
  const { data: letzter } = await db.from("social_posts").select("aktualisiert_am")
    .eq("user_id", userId).eq("quelle", "api").order("aktualisiert_am", { ascending: false })
    .limit(1).maybeSingle();
  if (letzter && Date.now() - new Date(letzter.aktualisiert_am).getTime() < 600_000) {
    throw new Error("Instagram wurde gerade erst abgerufen. Bitte warten Sie einige Minuten.");
  }
  let token: string = row.access_token;

  // Langzeit-Token verlängern (60 Tage gültig), höchstens alle 7 Tage
  const alt = row.token_erneuert_am
    ? Date.now() - new Date(row.token_erneuert_am).getTime()
    : Infinity;
  if (alt > 7 * 86400_000) {
    try {
      const r = await ig("/refresh_access_token", token, { grant_type: "ig_refresh_token" });
      if (r.access_token) {
        token = r.access_token;
        await db.from("instagram_insights").update({
          access_token: token,
          token_erneuert_am: new Date().toISOString(),
        }).eq("user_id", userId);
      }
    } catch (e) {
      console.error("token refresh", e);
    }
  }

  const me = await ig(`/${V}/me`, token, {
    fields: "user_id,username,followers_count,follows_count,media_count",
  });

  // 1) Beiträge mit Kennzahlen
  const media: any[] = [];
  let next: string | null = null;
  let first = true;
  for (let page = 0; page < 6; page++) {
    let d: any;
    if (first) {
      d = await ig(`/${V}/me/media`, token, {
        fields:
          "id,caption,media_type,media_product_type,permalink,timestamp,like_count,comments_count,thumbnail_url,media_url",
        limit: "50",
      });
      first = false;
    } else {
      const res = await fetch(next!);
      d = await res.json();
      if (!res.ok || d.error) break;
    }
    media.push(...(d.data ?? []));
    next = d.paging?.next ?? null;
    if (!next) break;
  }

  const rows = await inBatches(media, 10, async (m) => {
    const typ = typOf(m);
    const ins = await mediaInsights(m.id, typ, token);
    const likes = num(ins.likes) ?? num(m.like_count);
    const kommentare = num(ins.comments) ?? num(m.comments_count);
    const shares = num(ins.shares);
    const saves = num(ins.saved);
    const inter = num(ins.total_interactions) ??
      ((likes ?? 0) + (kommentare ?? 0) + (shares ?? 0) + (saves ?? 0));
    const watch = typeof ins.ig_reels_avg_watch_time === "number"
      ? ins.ig_reels_avg_watch_time / 1000
      : null;
    return {
      user_id: userId,
      plattform: "instagram",
      externe_id: String(m.id),
      url: m.permalink ?? null,
      typ,
      caption: m.caption ?? null,
      hashtags: hashtags(m.caption ?? null),
      veroeffentlicht_am: m.timestamp,
      views: num(ins.views),
      reach: num(ins.reach),
      likes,
      kommentare,
      shares,
      saves,
      interaktionen: inter,
      wiedergabe_sekunden: watch,
      vorschau_url: m.thumbnail_url ?? m.media_url ?? null,
      quelle: "api",
      aktualisiert_am: new Date().toISOString(),
    };
  });
  for (let i = 0; i < rows.length; i += 100) {
    const { error } = await db.from("social_posts")
      .upsert(rows.slice(i, i + 100), { onConflict: "user_id,plattform,externe_id" });
    if (error) throw error;
  }

  // 2) Tagesverlauf: Reichweite und Follower-Zuwachs der letzten 30 Tage
  const now = Math.floor(Date.now() / 1000);
  const since = String(now - 29 * 86400);
  const until = String(now);
  const tage = new Map<string, Record<string, number | string | null>>();
  const tag = (iso: string) => iso.slice(0, 10);
  const slot = (t: string) => {
    if (!tage.has(t)) tage.set(t, { tag: t });
    return tage.get(t)!;
  };

  try {
    const d = await ig(`/${V}/me/insights`, token, {
      metric: "reach",
      period: "day",
      metric_type: "time_series",
      since,
      until,
    });
    for (const v of d.data?.[0]?.values ?? []) {
      slot(tag(v.end_time)).reach = num(v.value);
    }
  } catch (e) {
    console.error("reach", e);
  }

  try {
    const d = await ig(`/${V}/me/insights`, token, {
      metric: "follower_count",
      period: "day",
      since,
      until,
    });
    const werte = (d.data?.[0]?.values ?? []).map((v: any) => ({
      tag: tag(v.end_time),
      delta: num(v.value) ?? 0,
    })).sort((a: any, b: any) => a.tag.localeCompare(b.tag));
    let stand = me.followers_count ?? 0;
    for (let i = werte.length - 1; i >= 0; i--) {
      const s = slot(werte[i].tag);
      s.follower_zuwachs = werte[i].delta;
      s.follower = stand;
      stand -= werte[i].delta;
    }
  } catch (e) {
    console.error("follower_count", e);
  }

  // 30-Tage-Summen als heutiger Stand
  const heute = tag(new Date().toISOString());
  const h = slot(heute);
  h.follower = me.followers_count ?? null;
  for (const [metric, feld] of [
    ["views", "views"],
    ["profile_views", "profilaufrufe"],
    ["total_interactions", "interaktionen"],
  ] as const) {
    try {
      const d = await ig(`/${V}/me/insights`, token, {
        metric,
        period: "day",
        metric_type: "total_value",
        since,
        until,
      });
      h[feld] = num(d.data?.[0]?.total_value?.value);
    } catch (e) {
      console.error(metric, e);
    }
  }
  const tageRows = [...tage.values()].map((t) => ({
    user_id: userId,
    plattform: "instagram",
    tag: t.tag,
    follower: t.follower ?? null,
    follower_zuwachs: t.follower_zuwachs ?? null,
    reach: t.reach ?? null,
    views: t.views ?? null,
    profilaufrufe: t.profilaufrufe ?? null,
    interaktionen: t.interaktionen ?? null,
  }));
  if (tageRows.length) {
    const { error } = await db.from("social_tagesstand")
      .upsert(tageRows, { onConflict: "user_id,plattform,tag" });
    if (error) throw error;
  }

  // 3) Zielgruppe (benötigt mindestens 100 Follower)
  const publikum: Record<string, unknown>[] = [];
  for (
    const [breakdown, art] of [
      ["country", "land"],
      ["city", "stadt"],
      ["age", "alter"],
      ["gender", "geschlecht"],
    ] as const
  ) {
    try {
      const d = await ig(`/${V}/me/insights`, token, {
        metric: "follower_demographics",
        period: "lifetime",
        metric_type: "total_value",
        breakdown,
      });
      const results = d.data?.[0]?.total_value?.breakdowns?.[0]?.results ?? [];
      for (const r of results) {
        publikum.push({
          user_id: userId,
          plattform: "instagram",
          art,
          schluessel: (r.dimension_values ?? []).join(" / "),
          wert: r.value ?? 0,
          stand: heute,
        });
      }
    } catch (e) {
      console.error("demographics", breakdown, e);
    }
  }
  if (publikum.length) {
    const { error } = await db.from("social_publikum")
      .upsert(publikum, { onConflict: "user_id,plattform,art,schluessel" });
    if (error) throw error;
  }

  await db.from("instagram_insights").update({
    insta_username: me.username ?? null,
    follower_count: me.followers_count ?? 0,
    updated_at: new Date().toISOString(),
  }).eq("user_id", userId);

  return {
    konto: me.username,
    follower: me.followers_count,
    beitraege: rows.length,
    tage: tageRows.length,
    publikum: publikum.length,
  };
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
    if (body.action === "instagram_sync") {
      return json(await syncInstagram(user.id));
    }
    return json({ error: "Unbekannte Aktion" }, 400);
  } catch (e) {
    console.error(e);
    return json({ error: (e as Error).message }, 500);
  }
});
