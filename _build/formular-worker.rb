# Formular-Baukasten · schreibt die Prüfregeln aller Formulare in den Worker
#
#   ruby website/_build/formular-worker.rb
#
# Ersetzt in dining-pass/notion-worker/worker.js den Block zwischen
# «// FORMULARE-START» und «// FORMULARE-ENDE». Danach den Worker neu bereitstellen.
require_relative "formular"

WORKER = File.expand_path("../../dining-pass/notion-worker/worker.js", __dir__)
ids = Dir[File.join(Formular::DIR, "*.yml")].map { |f| File.basename(f, ".yml") }.sort
regeln = ids.to_h { |id| [id, Formular.server(id)] }
block = "// FORMULARE-START (automatisch aus website/_build/formulare/*.yml, nicht von Hand ändern)\n" \
        "const FORMULARE = #{JSON.pretty_generate(regeln)};\n// FORMULARE-ENDE"
code = File.read(WORKER)
if code.include?("// FORMULARE-START")
  code = code.sub(%r{// FORMULARE-START.*?// FORMULARE-ENDE}m) { block }
else
  code = code.rstrip + "\n\n" + block + "\n"
end
File.write(WORKER, code)
puts "Worker aktualisiert: #{ids.join(", ")} (#{code.lines.size} Zeilen)"
