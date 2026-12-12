# Formular-Baukasten · liest _build/formulare/<id>.yml
#
#   Formular.html(id, lang)   → HTML-Schnipsel für eine Seite (build.rb, Platzhalter {{FORMULAR:id}})
#   Formular.server(id)       → Prüfregeln für den Worker (formular-worker.rb)
#
# Die Konfiguration wird beim Bauen geprüft. Fehler brechen den Build ab, damit nie ein
# kaputtes Formular online geht.

require "yaml"
require "json"
require "cgi"

module Formular
  DIR = File.join(__dir__, "formulare")
  ZIEL = "https://tk-dining-pass.tablekansai.workers.dev/formular"
  TYPEN = %w[text textarea email telefon datum einfach auswahl mehrfach zustimmung info].freeze
  MIT_OPTIONEN = %w[einfach auswahl mehrfach zustimmung].freeze
  SPRACHEN = %w[de fr en].freeze

  module_function

  def laden(id)
    datei = File.join(DIR, "#{id}.yml")
    raise "Formular «#{id}» nicht gefunden (#{datei})" unless File.exist?(datei)
    c = YAML.safe_load(File.read(datei), aliases: false)
    pruefen!(c, id)
    c
  end

  def alle_felder(c)
    c["seiten"].flat_map { |s| s["felder"] }
  end

  def pruefen!(c, id)
    fehler = []
    fehler << "id fehlt oder passt nicht zum Dateinamen" unless c["id"] == id
    ids = {}
    alle_felder(c).each do |f|
      fid = f["id"].to_s
      fehler << "Feld ohne id" if fid.empty?
      fehler << "Feld-ID doppelt: #{fid}" if ids[fid]
      ids[fid] = f
      fehler << "#{fid}: unbekannter Typ #{f["typ"]}" unless TYPEN.include?(f["typ"])
      SPRACHEN.each { |l| fehler << "#{fid}: frage.#{l} fehlt" if f["frage"].is_a?(Hash) && f["frage"][l].to_s.empty? }
      if MIT_OPTIONEN.include?(f["typ"])
        opts = f["optionen"] || []
        fehler << "#{fid}: keine Optionen" if opts.empty?
        werte = opts.map { |o| o["wert"].to_s }
        fehler << "#{fid}: Optionswert doppelt" if werte.uniq.size != werte.size
        opts.each { |o| (o["nur"] || SPRACHEN).each { |l| fehler << "#{fid}: Option «#{o["wert"]}» ohne #{l}" if o[l].to_s.empty? } }
        fehler << "#{fid}: exklusiv «#{f["exklusiv"]}» ist keine Option" if f["exklusiv"] && !werte.include?(f["exklusiv"])
      end
    end
    alle_felder(c).each do |f|
      if (w = f["wenn"])
        ziel = ids[w["feld"]]
        if !ziel then fehler << "#{f["id"]}: wenn.feld «#{w["feld"]}» gibt es nicht"
        else
          bekannt = (ziel["optionen"] || []).map { |o| o["wert"] }
          (w["ist"] || []).each { |v| fehler << "#{f["id"]}: wenn-Wert «#{v}» ist keine Option von #{w["feld"]}" unless bekannt.include?(v) }
        end
      end
      fehler << "#{f["id"]}: nach «#{f["nach"]}» gibt es nicht" if f["nach"] && !ids[f["nach"]]
    end
    if (k = c["kontakt"])
      fehler << "kontakt.kanal «#{k["kanal"]}» gibt es nicht" unless ids[k["kanal"]]
      (k["ziel"] || {}).each { |wert, fid| fehler << "kontakt.ziel #{wert} → «#{fid}» gibt es nicht" unless ids[fid] }
    end
    raise "Formular «#{id}» hat Fehler:\n  - " + fehler.join("\n  - ") unless fehler.empty?
  end

  def tx(v, lang)
    v.is_a?(Hash) ? (v[lang] || v["de"]) : v
  end

  # Was der Browser bekommt: nur die Texte einer Sprache, keine Notion-Namen.
  def client(id, lang)
    c = laden(id)
    texte = (c["texte"] || {}).transform_values { |v| tx(v, lang) }
    {
      id: c["id"], sprache: lang, ziel: ZIEL, turnstile: c["turnstile_sitekey"].to_s.empty? ? nil : c["turnstile_sitekey"],
      kontakt: c["kontakt"], name_feld: c["name_feld"], texte: texte,
      seiten: c["seiten"].map do |s|
        { titel: tx(s["titel"], lang), felder: s["felder"].map do |f|
          g = { id: f["id"], typ: f["typ"], frage: tx(f["frage"], lang) }
          %w[hilfe platzhalter kompakt wechseln].each { |k| g[k.to_sym] = tx(f[k], lang) if f[k] }
          %w[pflicht max wenn nach ab_heute halb reihe exklusiv autocomplete preise].each { |k| g[k.to_sym] = f[k] unless f[k].nil? }
          g[:auto] = f["auto"].merge("sonst" => tx(f["auto"]["sonst"], lang)) if f["auto"]
          g[:optionen] = f["optionen"].reject { |o| o["versteckt"] || (o["nur"] && !o["nur"].include?(lang)) }.map { |o| { wert: o["wert"], text: o[lang] } } if f["optionen"]
          g
        end }
      end
    }
  end

  def html(id, lang)
    json = JSON.generate(client(id, lang)).gsub("</", "<\\/")
    <<~HTML
      <form id="fm" class="fm" novalidate aria-live="polite"><noscript>#{{ "fr" => "Ce formulaire nécessite JavaScript.", "en" => "This form requires JavaScript." }[lang] || "Dieses Formular braucht JavaScript."}</noscript></form>
      <script type="application/json" id="fm-config">#{json}</script>
      <script src="/assets/formular/formular.js?v=#{version}" defer></script>
    HTML
  end

  def version
    File.mtime(File.join(__dir__, "..", "assets", "formular", "formular.js")).to_i.to_s(36)
  end

  # Was der Worker bekommt: Regeln zum Prüfen + Zuordnung zu Notion, Fragen auf Deutsch für die Notion-Seite.
  def server(id)
    c = laden(id)
    {
      id: c["id"], datenbank: c["notion_datenbank"], nummer_spalte: c["nummer_spalte"], nummer_praefix: c["nummer_praefix"],
      kontakt: c["kontakt"], name_feld: c["name_feld"], seiteninhalt: c["seiteninhalt"] == true,
      felder: alle_felder(c).reject { |f| f["typ"] == "info" }.map do |f|
        g = { id: f["id"], typ: f["typ"], frage: tx(f["frage"], "de") }
        %w[pflicht max wenn nach ab_heute notion exklusiv].each { |k| g[k.to_sym] = f[k] unless f[k].nil? }
        g[:optionen] = f["optionen"].map { |o| o["wert"] } if f["optionen"]
        g
      end
    }
  end
end
