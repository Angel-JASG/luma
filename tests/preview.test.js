#!/usr/bin/env node
// node tests/preview.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Preview = loadLibrary("core/Preview.js")

test("clasifica por extensión", () => {
  eq(Preview.kindFor("foto.PNG"), "image")
  eq(Preview.kindFor("main.rs"), "code")
  eq(Preview.kindFor("notas.md"), "text")
  eq(Preview.kindFor("doc.pdf"), "pdf")
  eq(Preview.kindFor("clip.mp4"), "video")
  eq(Preview.kindFor("voz.flac"), "audio")
  eq(Preview.kindFor("binario"), "other")
})

test("lenguaje legible para la cabecera", () => {
  eq(Preview.languageFor("main.rs"), "Rust")
  eq(Preview.languageFor("a/b.ts"), "TypeScript")
  eq(Preview.languageFor("x.unknown"), "")
})

test("tamaños humanos", () => {
  eq(Preview.humanSize(999), "999 B")
  eq(Preview.humanSize(2048), "2.0 KB")
  eq(Preview.humanSize(5 * 1024 * 1024), "5.0 MB")
  eq(Preview.humanSize(-1), "")
})

test("recorte de texto acotado", () => {
  const raw = Array.from({ length: 10 }, (_, i) => "línea " + i).join("\n")
  const clipped = Preview.clipText(raw, 4)
  eq(clipped.lines, undefined)
  eq(clipped.shown, 4)
  eq(clipped.total, 10)
  eq(clipped.clipped, true)
  eq(clipped.text.split("\n").length, 4)
})

test("metadatos de pdf y ffprobe", () => {
  eq(Preview.parsePdfInfo("Title: x\nPages:          12\nEncrypted: no"), 12)
  eq(isNaN(Preview.parsePdfInfo("nada")), true)
  const meta = Preview.parseFfprobe("width=1920\nheight=1080\nduration=95.4")
  eq(meta.width, 1920)
  eq(meta.height, 1080)
  eq(meta.duration, 95.4)
  eq(Preview.formatDuration(95.4), "1:35")
  eq(Preview.formatDuration(3671), "1:01:11")
})

test("quita BOM y caracteres de control", () => {
  eq(Preview.sanitizeText("\uFEFFhola"), "hola")
  eq(Preview.sanitizeText("a\u0000b\u001Fc"), "abc")
  eq(Preview.clipText("\uFEFFuno\ndos", 5).text.split("\n")[0], "uno")
})

summary("preview.test.js")
