#!/usr/bin/env node
// node tests/highlight.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const H = loadLibrary("core/Highlight.js")

function kinds(line, ext) {
  return H.highlightLine(line, H.familyFor(ext)).map((s) => s.type + ":" + s.text)
}

test("familia por extensión", () => {
  eq(H.familyFor("rs"), "clike")
  eq(H.familyFor("py"), "python")
  eq(H.familyFor("sh"), "shell")
  eq(H.familyFor("nope"), "other")
})

test("keywords, strings y comentarios", () => {
  eq(kinds('const x = "hola" // fin', "js"),
    ["keyword:const", "plain: x = ", "string:\"hola\"", "plain: ", "comment:// fin"])
  eq(kinds("def f():  # nota", "py"), ["keyword:def", "plain: f():  ", "comment:# nota"])
})

test("números y escape de HTML", () => {
  eq(kinds("x = 42", "js"), ["plain:x = ", "number:42"])
  eq(H.escapeHtml('<img src="x"> & co'), "&lt;img src=&quot;x&quot;&gt; &amp; co")
})

test("una cadena sin cerrar no se come el resto del archivo", () => {
  const spans = H.highlightLine('x = "sin cerrar', "js")
  eq(spans[spans.length - 1].type, "string")
})

test("rich text escapa y conserva columnas", () => {
  const html = H.toRichText([H.highlightLine('a < b = "x"', "js")], { string: "#abc" })
  eq(html.indexOf("&lt;") !== -1, true)
  eq(html.indexOf("&nbsp;") !== -1, true)
  eq(html.indexOf('<span style="color:#abc">') !== -1, true)
})

test("trunca archivos largos", () => {
  const long = Array.from({ length: 500 }, (_, i) => "line " + i).join("\n")
  eq(H.highlight(long, "txt").truncated, true)
  eq(H.highlight("a\nb", "txt").truncated, false)
})

summary("highlight.test.js")
