/* Formular-Baukasten · Engine (läuft im Browser)
 *
 * Liest die Konfiguration aus <script type="application/json" id="fm-config"> (von build.rb erzeugt),
 * baut daraus ein mehrseitiges Formular, prüft die Eingaben, speichert Zwischenstände im Browser
 * und schickt die Antworten an den Worker. Keine Abhängigkeiten, kein Tracking.
 */
(function () {
  "use strict";
  var root = document.getElementById("fm");
  var cfgEl = document.getElementById("fm-config");
  if (!root || !cfgEl) return;
  var C = JSON.parse(cfgEl.textContent);
  var L = C.sprache;
  var T = Object.assign({
    weiter: L === "fr" ? "Continuer" : L === "en" ? "Continue" : "Weiter",
    zurueck: L === "fr" ? "Retour" : L === "en" ? "Back" : "Zurück",
    senden: L === "fr" ? "Envoyer la demande" : L === "en" ? "Send request" : "Anfrage senden",
    sendet: L === "fr" ? "Envoi en cours…" : L === "en" ? "Sending…" : "Wird gesendet…",
    schritt: L === "fr" ? "Étape {n} sur {m}" : L === "en" ? "Step {n} of {m}" : "Schritt {n} von {m}",
    pflicht: L === "fr" ? "Merci de répondre à cette question." : L === "en" ? "Please answer this question." : "Bitte beantworte diese Frage.",
    alle: L === "fr" ? "Merci de cocher toutes les cases." : L === "en" ? "Please confirm all points." : "Bitte bestätige alle Punkte.",
    max: L === "fr" ? "Maximum {n} réponses." : L === "en" ? "Maximum {n} answers." : "Höchstens {n} Antworten.",
    email: L === "fr" ? "Cette adresse e-mail semble incorrecte." : L === "en" ? "This email address doesn’t look right." : "Diese E-Mail-Adresse scheint nicht zu stimmen.",
    telefon: L === "fr" ? "Merci d’indiquer le numéro avec l’indicatif du pays, p. ex. +41 79 123 45 67." : L === "en" ? "Please include the country code, e.g. +1 555 123 4567." : "Bitte gib die Nummer mit Ländervorwahl an, z. B. +41 79 123 45 67.",
    datum_vergangen: L === "fr" ? "Cette date est déjà passée." : L === "en" ? "This date is in the past." : "Dieses Datum liegt in der Vergangenheit.",
    datum_nach: L === "fr" ? "La date de départ doit suivre la date d’arrivée." : L === "en" ? "Departure must be after arrival." : "Die Abreise muss nach der Ankunft liegen.",
    optional: L === "fr" ? "facultatif" : L === "en" ? "optional" : "optional",
    gespeichert: L === "fr" ? "Vos réponses sont enregistrées dans ce navigateur jusqu’à l’envoi." : L === "en" ? "Your answers are saved in this browser until you send them." : "Deine Antworten bleiben in diesem Browser gespeichert, bis du sie sendest.",
    neu: L === "fr" ? "Effacer et recommencer" : L === "en" ? "Clear and start over" : "Löschen und neu beginnen"
  }, C.texte || {});

  var SPEICHER = "fm:" + C.id + ":" + L;
  var A = {};            // Antworten: id → String | Array
  var seite = 0;
  var start = Date.now();
  var felder = [];
  C.seiten.forEach(function (s) { s.felder.forEach(function (f) { felder.push(f); }); });
  var feld = function (id) { return felder.find(function (f) { return f.id === id; }); };

  // ---------- kleine Helfer ----------
  function esc(s) { return String(s == null ? "" : s).replace(/[&<>"']/g, function (c) { return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" }[c]; }); }
  // **fett** und [Text](Link), sonst nur Text
  function md(s) {
    return esc(s).replace(/\*\*(.+?)\*\*/g, "<strong>$1</strong>")
      .replace(/\[([^\]]+)\]\(((?:https?:|mailto:|\/)[^)\s]*)\)/g, function (_, t, u) {
        var ext = /^https?:/.test(u) ? ' target="_blank" rel="noopener"' : "";
        return '<a href="' + u + '"' + ext + ">" + t + "</a>";
      });
  }
  function fill(s, o) { return String(s).replace(/\{(\w+)\}/g, function (_, k) { return o[k] != null ? o[k] : ""; }); }
  function leer(v) { return v == null || (Array.isArray(v) ? v.length === 0 : String(v).trim() === ""); }
  function heute() { var d = new Date(); d.setMinutes(d.getMinutes() - d.getTimezoneOffset()); return d.toISOString().slice(0, 10); }
  function sichtbar(f) {
    if (!f.wenn) return true;
    if (!sichtbar(feld(f.wenn.feld))) return false;
    var v = A[f.wenn.feld];
    var werte = Array.isArray(v) ? v : [v];
    return werte.some(function (w) { return f.wenn.ist.indexOf(w) >= 0; });
  }
  function speichern() { try { localStorage.setItem(SPEICHER, JSON.stringify({ A: A, seite: seite, t: Date.now() })); } catch (e) {} }
  function laden() {
    try {
      var s = JSON.parse(localStorage.getItem(SPEICHER) || "null");
      if (s && Date.now() - s.t < 1000 * 60 * 60 * 24 * 30) { A = s.A || {}; seite = Math.min(s.seite || 0, C.seiten.length - 1); return true; }
    } catch (e) {}
    return false;
  }

  // ---------- Prüfen ----------
  function fehlerVon(f) {
    if (!sichtbar(f) || f.typ === "info") return "";
    var v = A[f.id];
    if (f.typ === "zustimmung") return (v || []).length === f.optionen.length ? "" : T.alle;
    if (f.pflicht && leer(v)) return T.pflicht;
    if (leer(v)) return "";
    if (f.max && Array.isArray(v) && v.length > f.max) return fill(T.max, { n: f.max });
    if (f.typ === "email" && !/^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(v.trim())) return T.email;
    if (f.typ === "telefon") {
      var z = v.replace(/[\s().\/-]/g, "");
      if (!/^(\+|00)[1-9]\d{6,14}$/.test(z)) return T.telefon;
    }
    if (f.typ === "datum") {
      if (f.ab_heute && v < heute()) return T.datum_vergangen;
      if (f.nach && A[f.nach] && v < A[f.nach]) return T.datum_nach;
    }
    return "";
  }

  // ---------- Darstellen ----------
  // Automatische Vorauswahl (z. B. Währung nach Telefonvorwahl oder Zeitzone), solange nicht von Hand gewechselt
  function autoWert(f) {
    var a = f.auto, nr = String(A[a.feld] || "").replace(/[\s().\/-]/g, "");
    if (nr.length > 3) {
      var r = (a.regeln || []).find(function (x) { return new RegExp(x.muster).test(nr); });
      return r ? r.wert : a.sonst;
    }
    var tz = ""; try { tz = Intl.DateTimeFormat().resolvedOptions().timeZone || ""; } catch (e) {}
    var zz = a.zeitzonen || {};
    if (zz[tz]) return zz[tz];
    var p = Object.keys(zz).find(function (k) { return /\/\*$/.test(k) && tz.indexOf(k.slice(0, -1)) === 0; });
    return p ? zz[p] : a.sonst;
  }
  function autoSetzen() {
    var manuell = A._manuell || {};
    felder.forEach(function (f) {
      if (!f.auto || manuell[f.id]) return;
      var w = autoWert(f);
      if (A[f.id] === w) return;
      A[f.id] = w;
      var el = root.querySelector('[data-feld="' + f.id + '"]'); if (el) el.outerHTML = feldHtml(f);
    });
  }

  function feldHtml(f) {
    var id = "fm-" + f.id;
    if (f.kompakt) { // nur eine Zeile mit kleinem Wechsel-Link statt einer Frage
      var andere = f.optionen.filter(function (o) { return o.wert !== A[f.id]; });
      return '<div class="fm-feld fm-kompakt" data-feld="' + f.id + '"' + (sichtbar(f) ? "" : " hidden") + '><p class="fm-hilfe">' +
        md(fill(f.kompakt, { wert: A[f.id] || "", preis: (f.preise || {})[A[f.id]] || "" })) + " " +
        andere.map(function (o) { return '<button type="button" class="fm-wechsel" data-feld="' + f.id + '" data-wert="' + esc(o.wert) + '">' + esc(fill(f.wechseln || "{anders}", { anders: o.text })) + "</button>"; }).join(" ") +
        '</p><p class="fm-fehler" id="' + id + '-f" role="alert"></p></div>';
    }
    var req = f.pflicht || f.typ === "zustimmung";
    var kopf = f.typ === "info"
      ? '<h3 class="fm-info-titel">' + esc(f.frage) + "</h3>"
      : '<' + (f.optionen ? "legend" : "label") + ' class="fm-frage"' + (f.optionen ? "" : ' for="' + id + '"') + ">" + esc(f.frage) +
        (req ? "" : ' <span class="fm-opt">(' + T.optional + ")</span>") + "</" + (f.optionen ? "legend" : "label") + ">";
    var hilfe = f.hilfe ? '<p class="fm-hilfe" id="' + id + '-h">' + md(f.hilfe) + "</p>" : "";
    var ein = "";
    var v = A[f.id];
    var aria = ' aria-describedby="' + id + '-h ' + id + '-f"' + (req ? ' aria-required="true"' : "");
    switch (f.typ) {
      case "text": case "email": case "telefon": case "datum":
        var typ = { text: "text", email: "email", telefon: "tel", datum: "date" }[f.typ];
        var ac = f.autocomplete || { email: "email", telefon: "tel" }[f.typ] || "off";
        var min = f.typ === "datum" && f.ab_heute ? ' min="' + heute() + '"' : "";
        if (f.typ === "datum" && f.nach && A[f.nach]) min = ' min="' + A[f.nach] + '"';
        ein = '<input class="fm-input" type="' + typ + '" id="' + id + '" name="' + f.id + '" autocomplete="' + ac + '"' + min +
          (f.platzhalter ? ' placeholder="' + esc(f.platzhalter) + '"' : "") + ' value="' + esc(v || "") + '"' + aria + ' maxlength="300">';
        break;
      case "textarea":
        ein = '<textarea class="fm-input" id="' + id + '" name="' + f.id + '" rows="3"' + (f.platzhalter ? ' placeholder="' + esc(f.platzhalter) + '"' : "") + aria + ' maxlength="3000">' + esc(v || "") + "</textarea>";
        break;
      case "auswahl":
        ein = '<select class="fm-input" id="' + id + '" name="' + f.id + '"' + aria + '><option value=""></option>' +
          f.optionen.map(function (o) { return '<option value="' + esc(o.wert) + '"' + (v === o.wert ? " selected" : "") + ">" + esc(o.text) + "</option>"; }).join("") + "</select>";
        break;
      case "einfach": case "mehrfach": case "zustimmung":
        var multi = f.typ !== "einfach";
        ein = '<div class="fm-optionen' + (f.reihe ? " fm-reihe" : "") + (f.typ === "zustimmung" ? " fm-zustimmung" : "") + '">' +
          f.optionen.map(function (o, i) {
            var an = multi ? (v || []).indexOf(o.wert) >= 0 : v === o.wert;
            return '<label class="fm-option"><input type="' + (multi ? "checkbox" : "radio") + '" name="' + f.id + '" value="' + esc(o.wert) + '"' + (an ? " checked" : "") + (i === 0 ? aria : "") + '><span class="fm-marke" aria-hidden="true"></span><span class="fm-otext">' + md(o.text) + "</span></label>";
          }).join("") + "</div>";
        break;
    }
    var tag = f.optionen ? "fieldset" : "div";
    return "<" + tag + ' class="fm-feld fm-' + f.typ + (f.halb ? " fm-halb" : "") + '" data-feld="' + f.id + '"' + (sichtbar(f) ? "" : " hidden") + ">" +
      kopf + hilfe + ein + '<p class="fm-fehler" id="' + id + '-f" role="alert"></p></' + tag + ">";
  }

  function kontaktBox() {
    var k = C.kontakt; if (!k) return "";
    var kanal = A[k.kanal], zielId = k.ziel[kanal];
    if (!kanal || !zielId || leer(A[zielId])) return "";
    var opt = (feld(k.kanal).optionen || []).find(function (o) { return o.wert === kanal; });
    return '<div class="fm-kontakt"><p class="fm-kontakt-titel">' + esc(T.kontakt_pruefen) + '</p><p><strong>' + esc(opt ? opt.text : kanal) + "</strong> · " + esc(A[zielId]) + "</p></div>";
  }

  function zeichnen(fokus) {
    var s = C.seiten[seite], n = C.seiten.length, letzte = seite === n - 1;
    root.innerHTML =
      '<div class="fm-kopf"><p class="fm-schritt">' + fill(T.schritt, { n: seite + 1, m: n }) + "</p>" +
      '<div class="fm-balken" aria-hidden="true"><span style="width:' + Math.round(((seite + 1) / n) * 100) + '%"></span></div></div>' +
      (seite === 0 && T.einleitung ? '<p class="fm-einleitung">' + md(T.einleitung) + "</p>" : "") +
      '<h2 class="fm-titel" tabindex="-1">' + esc(s.titel) + "</h2>" +
      '<div class="fm-felder">' + s.felder.map(feldHtml).join("") + "</div>" +
      (letzte ? '<div class="fm-kontakt-ort">' + kontaktBox() + "</div>" : "") +
      '<div class="fm-hp" aria-hidden="true"><label>Website <input type="text" name="website" tabindex="-1" autocomplete="off"></label></div>' +
      (letzte && C.turnstile ? '<div class="fm-turnstile"></div>' : "") +
      '<p class="fm-sendefehler" role="alert" hidden></p>' +
      '<div class="fm-knoepfe">' +
      (seite > 0 ? '<button type="button" class="fm-zurueck">← ' + esc(T.zurueck) + "</button>" : "<span></span>") +
      '<button type="submit" class="btn btn-primary fm-weiter">' + esc(letzte ? T.senden : T.weiter) + (letzte ? "" : " →") + "</button></div>" +
      '<p class="fm-speicher">' + esc(T.gespeichert) + ' <button type="button" class="fm-neu">' + esc(T.neu) + "</button></p>";
    if (letzte && C.turnstile) turnstile();
    if (fokus) { var h = root.querySelector(".fm-titel"); h.focus({ preventScroll: true }); root.scrollIntoView({ behavior: "smooth", block: "start" }); }
  }

  function zeigeFehler(f, text) {
    var el = root.querySelector('[data-feld="' + f.id + '"]'); if (!el) return;
    el.classList.toggle("fm-hat-fehler", !!text);
    el.querySelector(".fm-fehler").textContent = text;
    el.querySelectorAll("input, textarea, select").forEach(function (i) { if (text) i.setAttribute("aria-invalid", "true"); else i.removeAttribute("aria-invalid"); });
  }

  function seitePruefen() {
    var erster = null;
    C.seiten[seite].felder.forEach(function (f) {
      var t = fehlerVon(f); zeigeFehler(f, t);
      if (t && !erster) erster = f;
    });
    if (erster) {
      var el = root.querySelector('[data-feld="' + erster.id + '"]');
      el.scrollIntoView({ behavior: "smooth", block: "center" });
      var i = el.querySelector("input, textarea, select"); if (i) i.focus({ preventScroll: true });
    }
    return !erster;
  }

  // ---------- Eingaben ----------
  function lesen(e) {
    var t = e.target, id = t.name; if (!id || id === "website") return;
    var f = feld(id); if (!f) return;
    if (t.type === "checkbox") {
      var alt = A[id] || [];
      var neu = Array.prototype.slice.call(root.querySelectorAll('input[name="' + id + '"]:checked')).map(function (x) { return x.value; });
      if (f.exklusiv && t.checked) { // «keine …» schliesst die anderen aus und umgekehrt
        neu = t.value === f.exklusiv ? [f.exklusiv] : neu.filter(function (w) { return w !== f.exklusiv; });
        root.querySelectorAll('input[name="' + id + '"]').forEach(function (x) { x.checked = neu.indexOf(x.value) >= 0; });
      }
      A[id] = neu; void alt;
    } else A[id] = t.value;
    // abhängige Felder ein-/ausblenden
    felder.forEach(function (g) {
      if (!g.wenn) return;
      var el = root.querySelector('[data-feld="' + g.id + '"]'); if (el) el.hidden = !sichtbar(g);
    });
    if (f.typ === "datum") felder.forEach(function (g) { // Mindestdatum der Abreise nachführen
      if (g.nach === f.id) { var i = root.querySelector("#fm-" + g.id); if (i && t.value) i.min = t.value; }
    });
    var box = root.querySelector(".fm-kontakt-ort"); if (box) box.innerHTML = kontaktBox();
    autoSetzen();
    if (root.querySelector('[data-feld="' + id + '"].fm-hat-fehler')) zeigeFehler(f, fehlerVon(f));
    speichern();
  }
  root.addEventListener("input", lesen);
  root.addEventListener("change", lesen);
  root.addEventListener("focusout", function (e) {
    var f = feld(e.target.name); if (f && !leer(A[f.id]) && /^(text|email|telefon|datum)$/.test(f.typ)) zeigeFehler(f, fehlerVon(f));
  });
  root.addEventListener("click", function (e) {
    var w = e.target.closest(".fm-wechsel");
    if (w) { var wf = feld(w.dataset.feld); A[wf.id] = w.dataset.wert; A._manuell = Object.assign({}, A._manuell, { [wf.id]: true }); root.querySelector('[data-feld="' + wf.id + '"]').outerHTML = feldHtml(wf); speichern(); }
    if (e.target.closest(".fm-zurueck")) { seite--; speichern(); zeichnen(true); }
    if (e.target.closest(".fm-neu")) { try { localStorage.removeItem(SPEICHER); } catch (x) {} A = {}; seite = 0; zeichnen(true); }
  });
  root.addEventListener("submit", function (e) {
    e.preventDefault();
    if (!seitePruefen()) return;
    if (seite < C.seiten.length - 1) { seite++; speichern(); zeichnen(true); return; }
    senden();
  });

  // ---------- Senden ----------
  var tsToken = "";
  function turnstile() {
    var el = root.querySelector(".fm-turnstile"); if (!el) return;
    function rendern() { window.turnstile.render(el, { sitekey: C.turnstile, language: L, callback: function (t) { tsToken = t; } }); }
    if (window.turnstile) return rendern();
    var s = document.createElement("script");
    s.src = "https://challenges.cloudflare.com/turnstile/v0/api.js?render=explicit"; s.async = true; s.onload = rendern;
    document.head.appendChild(s);
  }

  function senden() {
    var knopf = root.querySelector(".fm-weiter"), meldung = root.querySelector(".fm-sendefehler");
    knopf.disabled = true; knopf.textContent = T.sendet; meldung.hidden = true;
    var daten = {};
    felder.forEach(function (f) { if (sichtbar(f) && f.typ !== "info" && !leer(A[f.id])) daten[f.id] = A[f.id]; });
    var body = {
      formular: C.id, sprache: L, antworten: daten,
      dauer: Math.round((Date.now() - start) / 1000),
      website: (root.querySelector('input[name="website"]') || {}).value || "",
      turnstile: tsToken, seite: location.pathname
    };
    fetch(C.ziel, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(body) })
      .then(function (r) { return r.json().catch(function () { return {}; }).then(function (j) { if (!r.ok || !j.ok) throw new Error(j.fehler || r.status); return j; }); })
      .then(function (j) { try { localStorage.removeItem(SPEICHER); } catch (x) {} danke(j.nummer); })
      .catch(function (err) {
        console.warn("Formular:", err);
        meldung.innerHTML = md(T.fehler_senden); meldung.hidden = false;
        knopf.disabled = false; knopf.textContent = T.senden;
        if (window.turnstile && C.turnstile) { try { window.turnstile.reset(); } catch (x) {} }
      });
  }

  function danke(nummer) {
    var k = C.kontakt || {}, kanal = A[k.kanal], zielId = (k.ziel || {})[kanal];
    var opt = kanal && (feld(k.kanal).optionen || []).find(function (o) { return o.wert === kanal; });
    var vorname = String(A[C.name_feld] || "").trim().split(/\s+/)[0];
    var o = { vorname: esc(vorname), nummer: esc(nummer || ""), kanal: esc(opt ? opt.text : kanal || ""), ziel: esc(zielId ? A[zielId] : "") };
    root.innerHTML =
      '<div class="fm-danke">' +
      '<h2 class="fm-titel" tabindex="-1">' + fill(esc(T.danke_titel), o).replace(/,\s*!/, "!").replace(/,\s*\./, ".") + "</h2>" +
      '<p class="fm-danke-text">' + fill(md(T.danke_text), o) + "</p>" +
      (T.danke_falsch ? '<p class="fm-hilfe">' + md(T.danke_falsch) + "</p>" : "") +
      (T.danke_schritte ? '<ol class="fm-schritte">' + T.danke_schritte.map(function (s) { return "<li>" + md(s) + "</li>"; }).join("") + "</ol>" : "") +
      (T.danke_schluss ? '<p class="fm-danke-schluss">' + md(T.danke_schluss) + "</p>" : "") +
      "</div>";
    var h = root.querySelector(".fm-titel"); h.focus({ preventScroll: true });
    root.scrollIntoView({ behavior: "smooth", block: "start" });
  }

  // ---------- Start ----------
  laden();
  autoSetzen();
  // Optionen in der Sprache aufbereiten (versteckte weglassen, aber gespeicherte Werte behalten)
  zeichnen(false);
})();
