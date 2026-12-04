# Lädt die japanische Schrift (Noto Serif JP) neu, nur mit den Zeichen, die auf der Website vorkommen.
#   ruby _build/jp-font.rb
require "cgi"
require "open-uri"
root = File.expand_path("..", __dir__)
chars = Dir[File.join(root, "*.html")].map { |f| File.read(f, encoding: "utf-8").scan(/[\p{Han}\p{Hiragana}\p{Katakana}]/) }.flatten.uniq.sort.join
ua = "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/124.0 Safari/537.36"
css = URI.open("https://fonts.googleapis.com/css2?family=Noto+Serif+JP:wght@500&text=#{CGI.escape(chars)}", "User-Agent" => ua).read
url = css[/url\((https:[^)]+)\)/, 1] or abort("Keine Schrift-URL gefunden")
File.binwrite(File.join(root, "assets/fonts/noto-serif-jp-subset.woff2"), URI.open(url, "User-Agent" => ua).read)
puts "#{chars.size} Zeichen: #{chars}"
