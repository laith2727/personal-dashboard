import { pruefeAntwort } from "./pruefen.ts";

function gleich(a: unknown, b: unknown) {
  if (JSON.stringify(a) !== JSON.stringify(b)) throw new Error(`${JSON.stringify(a)} statt ${JSON.stringify(b)}`);
}

Deno.test("Kontaktdaten: nur bekannte Felder, gekürzt, Name Pflicht", () => {
  gleich(pruefeAntwort("kontakt", { name: " Ada\n ", rolle: "admin", telefon: 5 }), { name: "Ada" });
  gleich(typeof pruefeAntwort("kontakt", { telefon: "1" }), "string");
  gleich(typeof pruefeAntwort("kontakt", { name: "A", email: "falsch" }), "string");
});

Deno.test("Unterschrift: nur PNG, andere Arten nehmen nichts an", () => {
  gleich(pruefeAntwort("rechnung", { unterschrift: "iVBORw0KGgoAAAA=" }), { unterschrift: "iVBORw0KGgoAAAA=" });
  gleich(typeof pruefeAntwort("rechnung", { unterschrift: "<svg>" }), "string");
  gleich(typeof pruefeAntwort("galerie", { name: "x" }), "string");
});
