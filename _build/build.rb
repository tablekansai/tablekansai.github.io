# TABLE KANSAI · Seitengenerator
#
# Setzt jede Datei aus _build/pages/ in das gemeinsame Layout (Head, Header, Footer)
# und schreibt das fertige HTML in den Website-Ordner.
#
#   ruby _build/build.rb
#
# Aufbau einer Seitendatei:
#   slug: restaurant-reservieren-kyoto   (index = Startseite)
#   lang: de | fr | en
#   alt: <slug der Seite in einer anderen Sprache>
#        Seiten, die über alt verbunden sind, bilden eine Sprachgruppe (auch über Umwege).
#        Für eine EN-Seite reicht alt: <DE-Slug>, die FR-Seite findet der Build über die DE-Seite.
#   title: ...
#   description: ...
#   image: /assets/img/...               (optional, Vorschaubild für WhatsApp & Co.)
#   hero: dark | light                   (dark = Seite beginnt mit dunklem Bild, Header transparent)
#   robots: noindex                      (optional)
#   redirect: /ziel                      (optional, erzeugt eine Weiterleitungsseite)
#   ---
#   <HTML des Seiteninhalts>
#
# Platzhalter im Inhalt: {{TALLY}} {{HOME}} {{TEAM}} {{PRICE}} {{PRICE_USD}}

require "cgi"
require_relative "formular"

ROOT  = File.expand_path("..", __dir__)
PAGES = File.join(__dir__, "pages")
SITE  = "https://tablekansai.com"
PRICE = "39"     # Servicehonorar in CHF/EUR – an einer Stelle ändern
PRICE_USD = "45" # Servicehonorar in USD (englische Seiten)
LANGS = %w[de fr en].freeze

# Vorschau-Modus: solange die Seite nur unter tablekansai.github.io läuft (Domain noch bei Infomaniak).
# true  = Suchmaschinen gesperrt, keine CNAME-Datei (sonst leitet GitHub auf die alte Seite um)
# false = Domain-Umstellung erledigt: Seite für Google offen, CNAME «tablekansai.com»
PREVIEW = false

T = {
  "de" => {
    locale: "de_CH", home: "/", team: "/team", tally: "/anfrage", guide: ["Ratgeber", "/ratgeber"],
    nav: [["Ablauf", "/#ablauf"], ["Dining Pass", "/#pass"], ["Über uns", "/team"], ["FAQ", "/#faq"]],
    cta: "Anfragen", contact: "Kontakt", menu: "Menü", skip: "Zum Inhalt springen", lang_label: "Sprache",
    nav_label: "Hauptnavigation", legal_label: "Rechtliches",
    thanks: "Danke für das wunderbare Essen.", place: "Ort", place_lines: ["Bern, Schweiz", "Osaka · Kyoto · Kobe"],
    request: "Reservation anfragen ↗︎", home_label: "TABLE KANSAI Startseite",
    legal: [["Impressum", "/impressum"], ["Datenschutz", "/datenschutzbestimmungen"], ["Buchungsbedingungen", "/buchungsbedingungen"]],
  },
  "fr" => {
    locale: "fr_CH", home: "/fr", team: "/fr-team", tally: "/fr-demande", guide: ["Guides", "/guide"],
    nav: [["Déroulement", "/fr#ablauf"], ["Dining Pass", "/fr#pass"], ["À propos", "/fr-team"], ["FAQ", "/fr#faq"]],
    cta: "Réserver", contact: "Contact", menu: "Menu", skip: "Aller au contenu", lang_label: "Langue",
    nav_label: "Navigation principale", legal_label: "Informations légales",
    thanks: "Merci pour ce merveilleux repas.", place: "Lieu", place_lines: ["Berne, Suisse", "Osaka · Kyoto · Kobe"],
    request: "Demander une réservation ↗︎", home_label: "Page d’accueil TABLE KANSAI",
    legal: [["Mentions légales", "/fr-mentions-legales"], ["Politique de confidentialité", "/fr-politique-de-confidentialite"], ["Conditions de réservation", "/fr-conditions-de-reservation"]],
  },
  "en" => {
    locale: "en_US", home: "/en", team: "/en-team", tally: "/en-request", guide: ["Guides", "/guides"],
    nav: [["How it works", "/en#ablauf"], ["Dining Pass", "/en#pass"], ["About us", "/en-team"], ["FAQ", "/en#faq"]],
    cta: "Request", contact: "Contact", menu: "Menu", skip: "Skip to content", lang_label: "Language",
    nav_label: "Main navigation", legal_label: "Legal",
    thanks: "Thank you for the wonderful meal.", place: "Location", place_lines: ["Bern, Switzerland", "Osaka · Kyoto · Kobe"],
    request: "Request a reservation ↗︎", home_label: "TABLE KANSAI home",
    legal: [["Imprint", "/en-imprint"], ["Privacy", "/en-privacy"], ["Booking terms", "/en-booking-terms"]],
  },
}
LANG_NAMES = { "de" => "Deutsch", "fr" => "Français", "en" => "English" }.freeze

# Englische Seiten: Besucher mit deutsch- oder französischsprachigem Browser landen auf der
# entsprechenden DE/FR-Seite (nur wenn es sie gibt). Nicht, wenn jemand selbst eine Sprache
# gewählt hat (localStorage tk-lang, gesetzt beim Klick auf DE/FR/EN), bei ?lang=en oder für Suchmaschinen.
SPRACHWAHL = <<~JS.strip
  <script>
  (function () {
    try {
      if (/[?&]lang=en/.test(location.search)) { localStorage.setItem("tk-lang", "en"); return; }
      if (/bot|crawl|spider|slurp|lighthouse/i.test(navigator.userAgent)) return;
      var w = localStorage.getItem("tk-lang");
      if (!w) { var n = String((navigator.languages && navigator.languages[0]) || navigator.language || ""); w = /^de/i.test(n) ? "de" : /^fr/i.test(n) ? "fr" : ""; }
      if (!w || w === "en") return;
      var l = document.querySelector('link[rel="alternate"][hreflang="' + w + '"]');
      if (l) location.replace(new URL(l.href).pathname + location.hash);
    } catch (e) {}
  })();
  </script>
JS


def url_for(slug)
  slug == "index" ? "/" : "/#{slug}"
end

def read_page(file)
  raw = File.read(file, encoding: "utf-8")
  head, body = raw.split(/^---\s*$\n/, 2)
  meta = {}
  head.each_line { |l| k, v = l.split(":", 2); meta[k.strip.to_sym] = v.to_s.strip if v }
  [meta, body.to_s]
end

def header_html(t, lang, urls)
  cur = ->(l) { lang == l ? ' aria-current="page"' : "" }
  kurz = LANGS.map { |l| %(<a href="#{urls[l]}" hreflang="#{l}" lang="#{l}" data-lang="#{l}"#{cur.(l)}>#{l.upcase}</a>) }.join("<span>/</span>")
  lang_fuss = LANGS.map { |l| %(<a href="#{urls[l]}" lang="#{l}" data-lang="#{l}"#{cur.(l)}>#{LANG_NAMES[l]}</a>) }.join(" · ")
  <<~HTML
    <a class="skip" href="#main">#{t[:skip]}</a>

    <header class="site-header" id="top">
      <nav class="nav-left" aria-label="#{t[:nav_label]}">
    #{t[:nav].map { |l, u| "    <a href=\"#{u}\">#{l}</a>" }.join("\n")}
      </nav>

      <a class="brand" href="#{t[:home]}" aria-label="#{t[:home_label]}">
        <svg viewBox="-100 -100 200 200" width="34" height="34" aria-hidden="true" class="brand-mark"><circle r="90" fill="none" stroke="currentColor" stroke-width="8"/><g fill="none" stroke="currentColor" stroke-width="8" stroke-linejoin="round" stroke-linecap="round" transform="translate(0,0) scale(1)"><path d="M0,-16 C-14,-28 -37,-40 -37,-60 A18.5,18.5 0 0 1 0,-64 A18.5,18.5 0 0 1 37,-60 C37,-40 14,-28 0,-16Z" transform="rotate(-60)"/><path d="M0,-16 C-14,-28 -37,-40 -37,-60 A18.5,18.5 0 0 1 0,-64 A18.5,18.5 0 0 1 37,-60 C37,-40 14,-28 0,-16Z" transform="rotate(60)"/><path d="M0,-16 C-14,-28 -37,-40 -37,-60 A18.5,18.5 0 0 1 0,-64 A18.5,18.5 0 0 1 37,-60 C37,-40 14,-28 0,-16Z" transform="rotate(180)"/><path d="M-4,-20 L-15,-58 Q0,-80 15,-58 L4,-20Z" transform="rotate(0)"/><path d="M-4,-20 L-15,-58 Q0,-80 15,-58 L4,-20Z" transform="rotate(120)"/><path d="M-4,-20 L-15,-58 Q0,-80 15,-58 L4,-20Z" transform="rotate(240)"/><circle r="8"/></g></svg>
        <span>TABLE KANSAI</span>
      </a>

      <div class="nav-right">
        <div class="lang" aria-label="#{t[:lang_label]}">
          #{kurz}
        </div>
        <a class="btn btn-small" href="#{t[:tally]}">#{t[:cta]}</a>
        <button class="menu-toggle" aria-expanded="false" aria-controls="mobile-menu">
          <span class="sr">#{t[:menu]}</span><i></i><i></i>
        </button>
      </div>
    </header>

    <div class="mobile-menu" id="mobile-menu" hidden>
    #{t[:nav].map { |l, u| "  <a href=\"#{u}\">#{l}</a>" }.join("\n")}
      <a href="mailto:contact@tablekansai.com">#{t[:contact]}</a>
      <div class="mobile-menu-foot">
        #{lang_fuss}
      </div>
    </div>
  HTML
end

def footer_html(t)
  guide = t[:guide] ? %(\n        <a href="#{t[:guide][1]}">#{t[:guide][0]}</a>) : ""
  <<~HTML
    <footer class="site-footer">
      <p class="footer-jp" lang="ja">ごちそうさま<br class="br-mobile">でした<span class="footer-dot" aria-hidden="true"></span></p>

      <div class="footer-top">
        <p class="footer-translation">#{t[:thanks]}</p>

        <div class="footer-info">
          <div>
            <p class="footer-label">#{t[:contact]}</p>
            <a href="mailto:contact@tablekansai.com">contact@tablekansai.com</a>
            <a href="#{t[:tally]}">#{t[:request]}</a>#{guide}
            <a href="https://www.instagram.com/tablekansai/" target="_blank" rel="noopener">Instagram @tablekansai</a>
          </div>
          <div>
            <p class="footer-label">#{t[:place]}</p>
    #{t[:place_lines].map { |p| "        <p>#{p}</p>" }.join("\n")}
          </div>
        </div>
      </div>

      <div class="footer-bottom">
        <p>© 2026 TABLE KANSAI</p>
        <nav aria-label="#{t[:legal_label]}">
    #{t[:legal].map { |l, u| "      <a href=\"#{u}\">#{l}</a>" }.join("\n")}
        </nav>
      </div>
    </footer>
  HTML
end

def redirect_html(meta)
  target = meta[:redirect]
  <<~HTML
    <!DOCTYPE html>
    <html lang="#{meta[:lang] || "de"}">
    <head>
      <meta charset="utf-8">
      <title>TABLE KANSAI</title>
      <meta name="robots" content="noindex">
      <link rel="canonical" href="#{SITE}#{target}">
      <meta http-equiv="refresh" content="0; url=#{target}">
    </head>
    <body><p><a href="#{target}">#{SITE}#{target}</a></p></body>
    </html>
  HTML
end

def page_html(meta, body, gruppe)
  lang = meta[:lang] || "de"
  t = T[lang]
  cur_url = url_for(meta[:slug])
  # URL je Sprache: Seite aus derselben Sprachgruppe, sonst Startseite dieser Sprache
  urls = LANGS.to_h { |l| [l, gruppe[l] ? url_for(gruppe[l]) : T[l][:home]] }
  urls[lang] = cur_url
  echte = LANGS.select { |l| gruppe[l] || l == lang }
  x_default = urls[echte.include?("en") ? "en" : (echte.include?("de") ? "de" : lang)]
  alternates = echte.map { |l| %(  <link rel="alternate" hreflang="#{l}" href="#{SITE}#{urls[l]}">) }.join("\n")
  image = meta[:image] || "/assets/img/kaiseki.jpg"
  dark = meta[:hero] == "dark"

  # Bausteine: {{TEIL:name}} fügt _build/teile/name.html ein (z.B. {{TEIL:huerden-de}})
  # Bausteine dürfen selbst Bausteine enthalten (z.B. gochiso-kasten-de → gochiso-form-de)
  3.times { body = body.gsub(/\{\{TEIL:([a-z0-9-]+)\}\}/) { File.read(File.join(__dir__, "teile", "#{$1}.html")) } }
  # Formular-Baukasten: {{FORMULAR:id}} setzt das Formular aus _build/formulare/id.yml ein
  body = body.gsub(/\{\{FORMULAR:([a-z0-9-]+)\}\}/) { Formular.html($1, lang) }
  body = body.gsub("{{TALLY}}", t[:tally]).gsub("{{HOME}}", t[:home]).gsub("{{TEAM}}", t[:team])
             .gsub("{{PRICE_USD}}", PRICE_USD).gsub("{{PRICE}}", PRICE)

  <<~HTML
    <!DOCTYPE html>
    <html lang="#{lang}">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>#{meta[:title]}</title>
      <meta name="description" content="#{meta[:description]}">
      #{meta[:robots] ? "<meta name=\"robots\" content=\"#{meta[:robots]}\">" : "<link rel=\"canonical\" href=\"#{SITE}#{cur_url}\">"}#{PREVIEW && !meta[:robots] ? "\n      <meta name=\"robots\" content=\"noindex\">" : ""}
    #{alternates}
      <link rel="alternate" hreflang="x-default" href="#{SITE}#{x_default}">
      <meta name="theme-color" content="#473B33">
      #{meta[:slug] == "index" ? %(<meta name="p:domain_verify" content="e21db1c283b23a12cf03c14b5569d043">) : ""}

      <meta property="og:type" content="website">
      <meta property="og:site_name" content="TABLE KANSAI">
      <meta property="og:title" content="#{meta[:og_title] || meta[:title]}">
      <meta property="og:description" content="#{meta[:description]}">
      <meta property="og:url" content="#{SITE}#{cur_url}">
      <meta property="og:image" content="#{SITE}#{image}">
      <meta property="og:locale" content="#{t[:locale]}">
      <meta name="twitter:card" content="summary_large_image">

      <link rel="icon" href="/favicon.ico?v=3" sizes="32x32">
      <link rel="icon" type="image/png" href="/assets/img/icon-192.png?v=3" sizes="192x192">
      <link rel="apple-touch-icon" href="/apple-touch-icon.png?v=3">
      <link rel="preload" href="/assets/fonts/instrument-serif.woff2" as="font" type="font/woff2" crossorigin>
      <link rel="preload" href="/assets/fonts/hanken-grotesk.woff2" as="font" type="font/woff2" crossorigin>
      <link rel="stylesheet" href="/assets/css/style.css">#{lang == "en" ? "\n" + SPRACHWAHL : ""}
    </head>
    <body class="#{dark ? "top-dark" : "top-light"}">

    #{header_html(t, lang, urls)}
    <main id="main">
    #{body.strip}
    </main>

    #{footer_html(t)}
    <script src="/assets/js/main.js" defer></script>
    <script data-goatcounter="https://tablekansai.goatcounter.com/count" async src="//gc.zgo.at/count.js"></script>
    </body>
    </html>
  HTML
end

# ---------- Build ----------
seiten = Dir[File.join(PAGES, "*.html")].sort.map do |file|
  meta, body = read_page(file)
  meta[:slug] or abort("#{file}: slug fehlt")
  [meta, body]
end

# Sprachgruppen: Seiten, die über alt verbunden sind (in beide Richtungen, auch über Umwege)
meta_von = seiten.to_h { |m, _| [m[:slug], m] }
nachbarn = Hash.new { |h, k| h[k] = [] }
seiten.each do |m, _|
  next unless m[:alt] && !m[:redirect]
  nachbarn[m[:slug]] << m[:alt]
  nachbarn[m[:alt]] << m[:slug]
end
GRUPPEN = {}
gruppe_von = lambda do |slug|
  GRUPPEN[slug] ||= begin
    besucht = [slug]
    offen = [slug]
    until offen.empty?
      nachbarn[offen.shift].each { |n| next if besucht.include?(n); besucht << n; offen << n }
    end
    besucht.each_with_object({}) do |s, g|
      m = meta_von[s]
      next unless m && !m[:redirect] && !m[:robots]
      g[m[:lang] || "de"] ||= s
    end
  end
end

# «Passend dazu» unter Ratgebern (verwandt.yml, Karten aus den Übersichtsseiten)
require "yaml"
VERWANDT = YAML.load_file(File.join(__dir__, "verwandt.yml"))
UEBERSICHT = { "de" => "ratgeber", "fr" => "guide", "en" => "guides" }
VERWANDT_TITEL = { "de" => "Passend dazu", "fr" => "À lire aussi", "en" => "Related guides" }
KARTEN = {}
UEBERSICHT.each_value do |ue|
  b = seiten.find { |m, _| m[:slug] == ue }&.last or next
  b.scan(%r{<li><a href="/([a-z0-9-]+)">.*?</a></li>}m) { KARTEN[$1] = $& }
end
de_von = lambda do |slug|
  g = gruppe_von.(slug)
  g["de"]
end
verwandt_block = lambda do |meta|
  lang = meta[:lang] || "de"
  ziele = VERWANDT[de_von.(meta[:slug])] or return nil
  karten = ziele.map { |z| s = gruppe_von.(z)[lang] or abort("verwandt: #{z} fehlt in #{lang}"); KARTEN[s] or abort("verwandt: #{s} fehlt in Übersicht") }
  %(\n  <aside class="verwandt">\n    <p class="eyebrow">#{VERWANDT_TITEL[lang]}</p>\n    <ul class="ratgeber-liste">\n      #{karten.join("\n      ")}\n    </ul>\n  </aside>\n)
end

written = []
seiten.each do |meta, body|
  slug = meta[:slug]
  if (vb = verwandt_block.(meta)) && body.include?("</article>")
    body = body.sub("</article>", vb + "</article>")
  end
  out = File.join(ROOT, "#{slug}.html")
  html = meta[:redirect] ? redirect_html(meta) : page_html(meta, body, gruppe_von.(slug))
  File.write(out, html)
  written << [slug, meta]
end

# Sitemap mit Sprachverknüpfungen
urls = written.reject { |_, m| m[:redirect] || m[:robots] }
by_slug = urls.to_h
xml = +%(<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n)
urls.each do |slug, _|
  xml << "  <url>\n    <loc>#{SITE}#{url_for(slug)}</loc>\n"
  g = gruppe_von.(slug).select { |_, s| by_slug[s] }
  if g.size > 1
    g.each { |lg, s| xml << %(    <xhtml:link rel="alternate" hreflang="#{lg}" href="#{SITE}#{url_for(s)}"/>\n) }
  end
  xml << "  </url>\n"
end
xml << "</urlset>\n"
File.write(File.join(ROOT, "sitemap.xml"), xml)

# robots.txt und CNAME je nach Vorschau-Modus
cname = File.join(ROOT, "CNAME")
if PREVIEW
  File.write(File.join(ROOT, "robots.txt"), "User-agent: *\nAllow: /\n") # noindex steht in jeder Seite
  File.delete(cname) if File.exist?(cname)
else
  File.write(File.join(ROOT, "robots.txt"), "User-agent: *\nAllow: /\nDisallow: /pass-generator/\n\nSitemap: #{SITE}/sitemap.xml\n")
  File.write(cname, "tablekansai.com\n")
end
puts PREVIEW ? "Vorschau-Modus: Suchmaschinen gesperrt, ohne CNAME" : "Live-Modus: CNAME tablekansai.com"

puts "#{written.size} Seiten geschrieben: #{written.map(&:first).join(', ')}"
