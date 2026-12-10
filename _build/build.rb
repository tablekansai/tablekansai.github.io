# TABLE KANSAI · Seitengenerator
#
# Setzt jede Datei aus _build/pages/ in das gemeinsame Layout (Head, Header, Footer)
# und schreibt das fertige HTML in den Website-Ordner.
#
#   ruby _build/build.rb
#
# Aufbau einer Seitendatei:
#   slug: restaurant-reservieren-kyoto   (index = Startseite)
#   lang: de | fr
#   alt: <slug der Seite in der anderen Sprache>
#   title: ...
#   description: ...
#   image: /assets/img/...               (optional, Vorschaubild für WhatsApp & Co.)
#   hero: dark | light                   (dark = Seite beginnt mit dunklem Bild, Header transparent)
#   robots: noindex                      (optional)
#   redirect: /ziel                      (optional, erzeugt eine Weiterleitungsseite)
#   ---
#   <HTML des Seiteninhalts>
#
# Platzhalter im Inhalt: {{TALLY}} {{HOME}} {{TEAM}} {{PRICE}}

require "cgi"
require_relative "formular"

ROOT  = File.expand_path("..", __dir__)
PAGES = File.join(__dir__, "pages")
SITE  = "https://tablekansai.com"
PRICE = "39" # Servicehonorar in CHF/EUR – an einer Stelle ändern

# Vorschau-Modus: solange die Seite nur unter tablekansai.github.io läuft (Domain noch bei Infomaniak).
# true  = Suchmaschinen gesperrt, keine CNAME-Datei (sonst leitet GitHub auf die alte Seite um)
# false = Domain-Umstellung erledigt: Seite für Google offen, CNAME «tablekansai.com»
PREVIEW = false

T = {
  "de" => {
    locale: "de_CH", home: "/", team: "/team", tally: "/anfrage", guide: ["Ratgeber", "/ratgeber"],
    nav: [["Ablauf", "/#ablauf"], ["Dining Pass", "/#pass"], ["Über uns", "/team"], ["FAQ", "/#faq"]],
    cta: "Anfragen", contact: "Kontakt", menu: "Menü", skip: "Zum Inhalt springen", lang_label: "Sprache",
    mobile_lang: ["Deutsch", "Français"], nav_label: "Hauptnavigation", legal_label: "Rechtliches",
    thanks: "Danke für das wunderbare Essen.", place: "Ort", place_lines: ["Bern, Schweiz", "Osaka · Kyoto · Kobe"],
    request: "Reservation anfragen ↗︎", home_label: "TABLE KANSAI Startseite",
    legal: [["Impressum", "/impressum"], ["Datenschutz", "/datenschutzbestimmungen"], ["Buchungsbedingungen", "/buchungsbedingungen"]],
  },
  "fr" => {
    locale: "fr_CH", home: "/fr", team: "/fr-team", tally: "/fr-demande", guide: ["Guides", "/guide"],
    nav: [["Déroulement", "/fr#ablauf"], ["Dining Pass", "/fr#pass"], ["À propos", "/fr-team"], ["FAQ", "/fr#faq"]],
    cta: "Réserver", contact: "Contact", menu: "Menu", skip: "Aller au contenu", lang_label: "Langue",
    mobile_lang: ["Deutsch", "Français"], nav_label: "Navigation principale", legal_label: "Informations légales",
    thanks: "Merci pour ce merveilleux repas.", place: "Lieu", place_lines: ["Berne, Suisse", "Osaka · Kyoto · Kobe"],
    request: "Demander une réservation ↗︎", home_label: "Page d’accueil TABLE KANSAI",
    legal: [["Mentions légales", "/fr-mentions-legales"], ["Politique de confidentialité", "/fr-politique-de-confidentialite"], ["Conditions de réservation", "/fr-conditions-de-reservation"]],
  },
}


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

def header_html(t, lang, alt_url, cur_url)
  de_url = lang == "de" ? cur_url : alt_url
  fr_url = lang == "fr" ? cur_url : alt_url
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
          <a href="#{de_url}" hreflang="de" lang="de"#{lang == "de" ? ' aria-current="page"' : ""}>DE</a><span>/</span><a href="#{fr_url}" hreflang="fr" lang="fr"#{lang == "fr" ? ' aria-current="page"' : ""}>FR</a>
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
        <a href="#{de_url}" lang="de"#{lang == "de" ? ' aria-current="page"' : ""}>#{t[:mobile_lang][0]}</a> · <a href="#{fr_url}" lang="fr"#{lang == "fr" ? ' aria-current="page"' : ""}>#{t[:mobile_lang][1]}</a>
      </div>
    </div>
  HTML
end

def footer_html(t)
  <<~HTML
    <footer class="site-footer">
      <p class="footer-jp" lang="ja">ごちそうさま<br class="br-mobile">でした<span class="footer-dot" aria-hidden="true"></span></p>

      <div class="footer-top">
        <p class="footer-translation">#{t[:thanks]}</p>

        <div class="footer-info">
          <div>
            <p class="footer-label">#{t[:contact]}</p>
            <a href="mailto:contact@tablekansai.com">contact@tablekansai.com</a>
            <a href="#{t[:tally]}">#{t[:request]}</a>
            <a href="#{t[:guide][1]}">#{t[:guide][0]}</a>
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

def page_html(meta, body)
  lang = meta[:lang] || "de"
  t = T[lang]
  cur_url = url_for(meta[:slug])
  alt_url = meta[:alt] ? url_for(meta[:alt] == "index" ? "index" : meta[:alt]) : (lang == "de" ? "/fr" : "/")
  de_url, fr_url = lang == "de" ? [cur_url, alt_url] : [alt_url, cur_url]
  image = meta[:image] || "/assets/img/kaiseki.jpg"
  dark = meta[:hero] == "dark"

  # Bausteine: {{TEIL:name}} fügt _build/teile/name.html ein (z.B. {{TEIL:huerden-de}})
  body = body.gsub(/\{\{TEIL:([a-z0-9-]+)\}\}/) { File.read(File.join(__dir__, "teile", "#{$1}.html")) }
  # Formular-Baukasten: {{FORMULAR:id}} setzt das Formular aus _build/formulare/id.yml ein
  body = body.gsub(/\{\{FORMULAR:([a-z0-9-]+)\}\}/) { Formular.html($1, lang) }
  body = body.gsub("{{TALLY}}", t[:tally]).gsub("{{HOME}}", t[:home]).gsub("{{TEAM}}", t[:team]).gsub("{{PRICE}}", PRICE)

  <<~HTML
    <!DOCTYPE html>
    <html lang="#{lang}">
    <head>
      <meta charset="utf-8">
      <meta name="viewport" content="width=device-width, initial-scale=1">
      <title>#{meta[:title]}</title>
      <meta name="description" content="#{meta[:description]}">
      #{meta[:robots] ? "<meta name=\"robots\" content=\"#{meta[:robots]}\">" : "<link rel=\"canonical\" href=\"#{SITE}#{cur_url}\">"}#{PREVIEW && !meta[:robots] ? "\n      <meta name=\"robots\" content=\"noindex\">" : ""}
      <link rel="alternate" hreflang="de" href="#{SITE}#{de_url}">
      <link rel="alternate" hreflang="fr" href="#{SITE}#{fr_url}">
      <link rel="alternate" hreflang="x-default" href="#{SITE}#{de_url}">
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
      <link rel="stylesheet" href="/assets/css/style.css">
    </head>
    <body class="#{dark ? "top-dark" : "top-light"}">

    #{header_html(t, lang, alt_url, cur_url)}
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
written = []
Dir[File.join(PAGES, "*.html")].sort.each do |file|
  meta, body = read_page(file)
  slug = meta[:slug] or abort("#{file}: slug fehlt")
  out = File.join(ROOT, "#{slug}.html")
  html = meta[:redirect] ? redirect_html(meta) : page_html(meta, body)
  File.write(out, html)
  written << [slug, meta]
end

# Sitemap mit Sprachverknüpfungen
urls = written.reject { |_, m| m[:redirect] || m[:robots] }
by_slug = urls.to_h
xml = +%(<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">\n)
urls.each do |slug, m|
  xml << "  <url>\n    <loc>#{SITE}#{url_for(slug)}</loc>\n"
  if m[:alt] && by_slug[m[:alt]]
    pair = { m[:lang] => slug, by_slug[m[:alt]][:lang] => m[:alt] }
    pair.each { |lg, s| xml << %(    <xhtml:link rel="alternate" hreflang="#{lg}" href="#{SITE}#{url_for(s)}"/>\n) }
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
