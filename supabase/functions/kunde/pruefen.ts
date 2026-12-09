const FELDER: Record<string, number> = {
  name: 120, unternehmen: 120, adresse: 160, plz_ort: 120, email: 160, telefon: 60, instagram: 60,
};

/** Gibt die bereinigte Antwort zurück oder als Text, was daran nicht stimmt. */
export function pruefeAntwort(art: string, a: unknown): Record<string, string> | string {
  if (!a || typeof a !== "object") return "Ungültige Angaben.";
  const o = a as Record<string, unknown>;
  if (art === "kontakt") {
    const r: Record<string, string> = {};
    for (const [k, max] of Object.entries(FELDER)) {
      // deno-lint-ignore no-control-regex
      const w = typeof o[k] === "string" ? (o[k] as string).replace(/[\u0000-\u001f]+/g, " ").trim().slice(0, max) : "";
      if (w) r[k] = w;
    }
    if (!r.name) return "Bitte geben Sie Ihren Namen an.";
    if (r.email && !/^[^@\s]+@[^@\s]+\.[^@\s]+$/.test(r.email)) return "Bitte prüfen Sie die E-Mail-Adresse.";
    return r;
  }
  if (art === "rechnung") {
    const u = o.unterschrift;
    // nur ein PNG in Base64
    if (typeof u !== "string" || u.length > 600_000 || !/^iVBORw0KGgo[A-Za-z0-9+/]+={0,2}$/.test(u)) {
      return "Bitte unterschreiben Sie im Feld.";
    }
    return { unterschrift: u };
  }
  return "Dieser Link nimmt keine Angaben an.";
}
