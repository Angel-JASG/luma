// JSONC para temas: comentarios de línea y bloque, y comas finales. No se
// evalúa nada: se quita lo que JSON no acepta y se delega en JSON.parse.

function strip(raw) {
  var text = String(raw === undefined || raw === null ? "" : raw)
  var out = ""
  var inString = false
  var escaped = false
  var lineComment = false
  var blockComment = false

  for (var i = 0; i < text.length; i++) {
    var ch = text.charAt(i)
    var next = text.charAt(i + 1)

    if (lineComment) {
      if (ch === "\n") {
        lineComment = false
        out += ch
      }
      continue
    }

    if (blockComment) {
      if (ch === "*" && next === "/") {
        blockComment = false
        i++
      }
      continue
    }

    if (inString) {
      out += ch
      if (escaped) {
        escaped = false
        continue
      }
      if (ch === "\\") {
        escaped = true
        continue
      }
      if (ch === "\"") inString = false
      continue
    }

    if (ch === "\"") {
      inString = true
      out += ch
      continue
    }

    if (ch === "/" && next === "/") {
      lineComment = true
      i++
      continue
    }

    if (ch === "/" && next === "*") {
      blockComment = true
      i++
      continue
    }

    out += ch
  }

  // Comas finales, solo fuera de cadenas: un regex global también tocaría un
  // texto que contenga ",}".
  var clean = ""
  var quoted = false
  var escape = false
  for (var j = 0; j < out.length; j++) {
    var current = out.charAt(j)
    if (quoted) {
      clean += current
      if (escape) {
        escape = false
        continue
      }
      if (current === "\\") {
        escape = true
        continue
      }
      if (current === "\"") quoted = false
      continue
    }
    if (current === "\"") {
      quoted = true
      clean += current
      continue
    }
    if (current === ",") {
      var k = j + 1
      while (k < out.length && /\s/.test(out.charAt(k))) k++
      if (out.charAt(k) === "}" || out.charAt(k) === "]") continue
    }
    clean += current
  }
  return clean
}

function parse(raw) {
  var parsed
  try {
    parsed = JSON.parse(strip(raw))
  } catch (error) {
    return { ok: false, error: String(error && error.message ? error.message : error) }
  }
  if (!parsed || typeof parsed !== "object" || Array.isArray(parsed))
    return { ok: false, error: "la raíz debe ser un objeto" }
  return { ok: true, value: parsed }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { strip: strip, parse: parse }
}
