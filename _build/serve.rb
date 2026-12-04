# Lokale Vorschau, die sich wie GitHub Pages verhält (/team → team.html, eigene 404-Seite)
#   ruby _build/serve.rb      →  http://127.0.0.1:8765
require "webrick"
root = File.expand_path("..", __dir__)
server = WEBrick::HTTPServer.new(Port: 8765, BindAddress: "127.0.0.1", DocumentRoot: root,
                                 AccessLog: [], Logger: WEBrick::Log.new($stderr, WEBrick::Log::WARN))
server.mount_proc "/" do |req, res|
  path = req.path == "/" ? "/index.html" : req.path
  file = File.join(root, path)
  file += ".html" if !File.file?(file) && File.file?(file + ".html")
  file = File.join(file, "index.html") if File.directory?(file) && File.file?(File.join(file, "index.html"))
  if File.file?(file) && File.expand_path(file).start_with?(root)
    res.body = File.binread(file)
    res.content_type = WEBrick::HTTPUtils.mime_type(file, WEBrick::HTTPUtils::DefaultMimeTypes)
    res.content_type += "; charset=utf-8" if file.end_with?(".html", ".css", ".js", ".xml", ".txt")
  else
    res.status = 404
    res.content_type = "text/html; charset=utf-8"
    res.body = File.binread(File.join(root, "404.html"))
  end
end
trap("INT") { server.shutdown }
puts "Vorschau: http://127.0.0.1:8765"
server.start
