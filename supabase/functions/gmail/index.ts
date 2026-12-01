import { createClient } from "npm:@supabase/supabase-js@2";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const SERVICE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
const CLIENT_ID = Deno.env.get("GOOGLE_CLIENT_ID") ?? "";
const CLIENT_SECRET = Deno.env.get("GOOGLE_CLIENT_SECRET") ?? "";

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
const enc = new TextEncoder();

async function authUser(req: Request) {
  const auth = req.headers.get("Authorization");
  if (!auth) return null;
  const client = createClient(SUPABASE_URL, ANON_KEY, {
    global: { headers: { Authorization: auth } },
  });
  const { data } = await client.auth.getUser();
  return data.user;
}

class NeedsReconnect extends Error {}

async function token(userId: string, need: string) {
  const { data: conn } = await admin().from("google_verbindungen")
    .select("refresh_token,google_email").eq("user_id", userId).maybeSingle();
  if (!conn) throw new NeedsReconnect("Google ist nicht verbunden");
  const res = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    body: new URLSearchParams({
      client_id: CLIENT_ID,
      client_secret: CLIENT_SECRET,
      refresh_token: conn.refresh_token,
      grant_type: "refresh_token",
    }),
  });
  const t = await res.json();
  if (!res.ok || !t.access_token) {
    throw new NeedsReconnect(t.error_description ?? "Google-Verbindung abgelaufen");
  }
  const scopes = String(t.scope ?? "");
  if (!scopes.includes(need)) {
    throw new NeedsReconnect(
      "Gmail ist noch nicht freigegeben. Verbinde Google im Kalender erneut.",
    );
  }
  return { access: t.access_token as string, email: conn.google_email as string | null, scopes };
}

const b64url = (bytes: Uint8Array) => {
  let s = "";
  for (const b of bytes) s += String.fromCharCode(b);
  return btoa(s).replace(/\+/g, "-").replace(/\//g, "_").replace(/=+$/, "");
};

const b64wrap = (b64: string) => b64.replace(/(.{76})/g, "$1\r\n");
const textB64 = (s: string) => b64wrap(btoa(String.fromCharCode(...enc.encode(s))));
const subjectEnc = (s: string) =>
  /^[\x20-\x7E]*$/.test(s) ? s : `=?UTF-8?B?${btoa(String.fromCharCode(...enc.encode(s)))}?=`;

const clean = (s: string) => s.replace(/[\r\n]+/g, " ").trim();

function buildMime(
  to: string,
  subject: string,
  body: string,
  attachment?: { filename: string; base64: string; mime?: string },
): string {
  const lines = [
    `To: ${clean(to)}`,
    `Subject: ${subjectEnc(clean(subject))}`,
    "MIME-Version: 1.0",
  ];
  if (!attachment) {
    lines.push(
      'Content-Type: text/plain; charset="UTF-8"',
      "Content-Transfer-Encoding: base64",
      "",
      textB64(body),
    );
    return lines.join("\r\n");
  }
  const boundary = "pd_" + crypto.randomUUID().replaceAll("-", "");
  const name = clean(attachment.filename).replace(/"/g, "");
  lines.push(
    `Content-Type: multipart/mixed; boundary="${boundary}"`,
    "",
    `--${boundary}`,
    'Content-Type: text/plain; charset="UTF-8"',
    "Content-Transfer-Encoding: base64",
    "",
    textB64(body),
    `--${boundary}`,
    `Content-Type: ${attachment.mime ?? "application/pdf"}; name="${name}"`,
    `Content-Disposition: attachment; filename="${name}"`,
    "Content-Transfer-Encoding: base64",
    "",
    b64wrap(attachment.base64),
    `--${boundary}--`,
    "",
  );
  return lines.join("\r\n");
}

async function gmail(path: string, access: string, init: RequestInit = {}) {
  const res = await fetch(`https://gmail.googleapis.com/gmail/v1/users/me/${path}`, {
    ...init,
    headers: {
      Authorization: `Bearer ${access}`,
      "Content-Type": "application/json",
      ...(init.headers ?? {}),
    },
  });
  const data = await res.json();
  if (!res.ok) throw new Error(data.error?.message ?? `Gmail-Fehler ${res.status}`);
  return data;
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
    if (body.action === "status") {
      try {
        const t = await token(user.id, "gmail.send");
        return json({
          connected: true,
          email: t.email,
          read: t.scopes.includes("gmail.readonly"),
        });
      } catch (e) {
        if (e instanceof NeedsReconnect) {
          return json({ connected: false, message: e.message });
        }
        throw e;
      }
    }

    if (body.action === "send") {
      const to = String(body.to ?? "").trim();
      if (!/^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(to)) {
        return json({ error: "Ungültige Empfänger-Adresse" }, 400);
      }
      const t = await token(user.id, "gmail.send");
      const raw = b64url(enc.encode(buildMime(
        to,
        String(body.subject ?? "").slice(0, 300),
        String(body.text ?? "").slice(0, 50000),
        body.attachment?.base64 ? body.attachment : undefined,
      )));
      if (body.draft === true) {
        const d = await gmail("drafts", t.access, {
          method: "POST",
          body: JSON.stringify({ message: { raw } }),
        });
        return json({ ok: true, draft: true, id: d.id });
      }
      const m = await gmail("messages/send", t.access, {
        method: "POST",
        body: JSON.stringify({ raw }),
      });
      return json({ ok: true, id: m.id, threadId: m.threadId });
    }

    if (body.action === "messages") {
      const email = String(body.email ?? "").trim();
      if (!/^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/.test(email)) {
        return json({ error: "Ungültige Adresse" }, 400);
      }
      const t = await token(user.id, "gmail.readonly");
      const q = encodeURIComponent(`from:${email} OR to:${email}`);
      const list = await gmail(`messages?q=${q}&maxResults=15`, t.access);
      const items = await Promise.all(
        (list.messages ?? []).map(async (m: any) => {
          const d = await gmail(
            `messages/${m.id}?format=metadata&metadataHeaders=Subject&metadataHeaders=From&metadataHeaders=To&metadataHeaders=Date`,
            t.access,
          );
          const h = (n: string) =>
            (d.payload?.headers ?? []).find((x: any) =>
              x.name.toLowerCase() === n.toLowerCase()
            )?.value ?? "";
          return {
            id: d.id,
            threadId: d.threadId,
            from: h("From"),
            to: h("To"),
            subject: h("Subject"),
            date: h("Date"),
            snippet: d.snippet ?? "",
          };
        }),
      );
      return json({ messages: items });
    }

    return json({ error: "Unbekannte Aktion" }, 400);
  } catch (e) {
    console.error(e);
    const reconnect = e instanceof NeedsReconnect;
    return json({ error: (e as Error).message, reconnect }, reconnect ? 403 : 500);
  }
});
