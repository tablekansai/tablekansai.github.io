// TABLE KANSAI · Anmeldung Spickkarte + Newsletter «Gochisō»
// Schickt die Angaben an den Worker (POST /newsletter). Brevo verschickt dann die Bestätigungsmail
// (Double-Opt-in); erst nach dem Klick dort kommt die Willkommensmail mit der Spickkarte.
(function () {
  const URL = "https://tk-dining-pass.tablekansai.workers.dev/newsletter";
  const ok = (e) => /^[^\s@]+@[^\s@]+\.[^\s@]{2,}$/.test(e);

  document.querySelectorAll(".gochiso-form").forEach((form) => {
    if (form.dataset.bereit) return;
    form.dataset.bereit = "1";
    const start = Date.now();
    const status = form.querySelector(".gf-status");
    const knopf = form.querySelector("button[type=submit]");
    const zeigen = (t) => { status.textContent = t || ""; status.classList.toggle("is-fehler", !!t); };

    form.addEventListener("submit", async (e) => {
      e.preventDefault();
      const email = form.email.value.trim();
      if (!ok(email)) { zeigen(form.dataset.ungueltig); form.email.focus(); return; }
      zeigen("");
      knopf.disabled = true;
      const r = form.querySelector("[name=reisezeit]:checked");
      const daten = {
        email,
        sprache: form.dataset.sprache || "de",
        reisezeit: r ? r.value : "",
        staedte: [...form.querySelectorAll("[name=staedte]:checked")].map((c) => c.value),
        quelle: location.pathname + (form.closest(".gochiso-kasten") ? "#kasten" : ""),
        website: form.website.value,
        dauer: Math.round((Date.now() - start) / 1000)
      };
      try {
        const res = await fetch(URL, { method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(daten) });
        const j = await res.json().catch(() => ({}));
        if (!res.ok || !j.ok) throw new Error(j.fehler || res.status);
        [...form.children].forEach((el) => { if (!el.classList.contains("gf-ok")) el.hidden = true; });
        form.querySelector(".gf-ok").hidden = false;
        try { window.goatcounter && window.goatcounter.count({ path: "newsletter-anmeldung" + location.pathname, title: "Newsletter-Anmeldung", event: true }); } catch (x) {}
      } catch (err) {
        zeigen(form.dataset.fehler);
        knopf.disabled = false;
      }
    });
  });
})();
