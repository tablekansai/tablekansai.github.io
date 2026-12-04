# tablekansai.com

Statische Website von TABLE KANSAI: HTML, CSS und etwas JavaScript, ohne Baukasten, ohne Cookies, ohne Fremdskripte.

## Wie die Seiten entstehen
Die fertigen `.html`-Dateien im Hauptordner werden **generiert**. Nicht direkt bearbeiten, sondern:

1. Inhalt in `_build/pages/<seite>.html` ändern (oben Titel, Beschreibung usw., unter `---` der Seiteninhalt)
2. `ruby _build/build.rb` ausführen. Das setzt Header, Footer und Head um jeden Inhalt und schreibt auch die `sitemap.xml`.

Header, Footer, Navigation, Tally-Links und der **Preis** (`PRICE`) stehen nur einmal, oben in `_build/build.rb`.

Weitere Helfer:
- `ruby _build/serve.rb`: lokale Vorschau auf http://127.0.0.1:8765 (verhält sich wie GitHub Pages)
- `ruby _build/jp-font.rb`: lädt die japanische Schrift neu, sobald neue japanische Zeichen auf der Seite vorkommen

## Seiten
| DE | FR |
|---|---|
| `/` | `/fr` |
| `/team` | `/fr-team` |
| `/restaurant-reservieren-kyoto` | `/reserver-un-restaurant-a-kyoto` |
| `/restaurant-reservieren-osaka` | `/reserver-un-restaurant-a-osaka` |
| `/restaurant-reservieren-japan` | `/reserver-un-restaurant-au-japon` |
| `/impressum` | `/fr-mentions-legales` |
| `/datenschutzbestimmungen` | `/fr-politique-de-confidentialite` |
| `/buchungsbedingungen` | `/fr-conditions-de-reservation` |

Die Adressen sind dieselben wie auf der alten Infomaniak-Seite, damit Google-Platzierungen erhalten bleiben.
Weiterleitungen: `/fr-reserver-restaurant-kyoto`, `/fr-reserver-restaurant-osaka`, `/datenschutz`. Dazu eine eigene `404.html`.

## Gestaltung
`assets/css/style.css`: Farben und Schriften oben unter `:root`. Schriften liegen lokal in `assets/fonts/`.

## Veröffentlichen (GitHub Pages)
1. Repo auf GitHub anlegen und diesen Ordner hochladen.
2. Settings → Pages → Branch `main`, Ordner `/ (root)`.
3. Bei Infomaniak im DNS: A-Records von `tablekansai.com` auf die vier GitHub-Pages-IPs, `www` als CNAME auf `<benutzername>.github.io`.
   **Nicht anfassen:** MX- und SPF-Einträge (Proton Mail) und den TXT-Eintrag `google-site-verification` (Search Console).
4. In GitHub „Enforce HTTPS“ aktivieren, sobald das Zertifikat bereit ist.
