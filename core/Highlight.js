// Tiny syntax highlighter. It never executes or interprets the file: it walks
// the text, tags the pieces (keyword/string/comment/number) and hands back
// spans. The QML side turns them into spans with theme colours.
//
// Everything that ends up as markup is escaped here, so a file containing
// `<script>` is shown, not rendered. Tested in node.

var KEYWORDS = {
  clike: ["const", "let", "var", "function", "return", "if", "else", "for", "while", "import",
    "from", "export", "default", "class", "new", "this", "async", "await", "try", "catch",
    "throw", "typeof", "instanceof", "interface", "type", "enum", "struct", "impl", "fn",
    "pub", "use", "mut", "match", "loop", "break", "continue", "true", "false", "null",
    "undefined", "void", "static", "final", "extends", "implements", "package", "public",
    "private", "protected", "switch", "case", "do", "in", "of", "as", "is", "and", "or",
    "not", "then", "end", "def", "lambda", "yield", "with", "pass", "raise", "component",
    "property", "signal", "readonly", "required", "on"],
  python: ["def", "class", "return", "if", "elif", "else", "for", "while", "import", "from",
    "as", "with", "try", "except", "finally", "raise", "pass", "lambda", "yield", "True",
    "False", "None", "and", "or", "not", "in", "is", "global", "nonlocal", "assert", "async",
    "await", "match", "case"],
  shell: ["if", "then", "else", "elif", "fi", "for", "while", "do", "done", "case", "esac",
    "function", "return", "local", "export", "readonly", "set", "unset", "in", "select", "until"],
  json: ["true", "false", "null"],
  yaml: ["true", "false", "null", "yes", "no"],
  toml: ["true", "false"],
  markdown: [],
  other: []
}

var LINE_COMMENT = {
  clike: ["//"],
  python: ["#"],
  shell: ["#"],
  yaml: ["#"],
  toml: ["#"],
  markdown: [],
  json: [],
  other: []
}

var FAMILY_BY_EXT = {
  js: "clike", mjs: "clike", cjs: "clike", ts: "clike", tsx: "clike", jsx: "clike",
  rs: "clike", go: "clike", c: "clike", h: "clike", cpp: "clike", hpp: "clike",
  java: "clike", kt: "clike", swift: "clike", qml: "clike", css: "clike", scss: "clike",
  html: "clike", cs: "clike", php: "clike", zig: "clike", dart: "clike", scala: "clike",
  py: "python", rb: "python", lua: "python",
  sh: "shell", bash: "shell", zsh: "shell", fish: "shell",
  json: "json", jsonc: "json",
  yaml: "yaml", yml: "yaml",
  toml: "toml", ini: "toml", conf: "toml",
  md: "markdown", markdown: "markdown",
  sql: "other", nix: "other", dockerfile: "shell", mk: "shell", cmake: "other"
}

// 140 lines is more than the preview pane can ever show; the rest was decoded,
// escaped and laid out for nothing on every keystroke.
var MAX_LINES = 140
var MAX_LINE_LENGTH = 240

function familyFor(ext) {
  var key = String(ext || "").toLowerCase()
  return FAMILY_BY_EXT[key] || "other"
}

function escapeHtml(value) {
  return String(value || "")
    .replace(/&/g, "&amp;")
    .replace(/</g, "&lt;")
    .replace(/>/g, "&gt;")
    .replace(/"/g, "&quot;")
}

function push(spans, type, text) {
  if (!text) return
  var last = spans.length > 0 ? spans[spans.length - 1] : null
  if (last && last.type === type) { last.text += text; return }
  spans.push({ type: type, text: text })
}

// Walks one line and returns spans. Comments swallow the rest of the line;
// strings stop at the same quote (or at the end of the line when unterminated).
function highlightLine(line, family) {
  var spans = []
  var text = String(line)
  var keywords = KEYWORDS[family] || []
  var comments = LINE_COMMENT[family] || []
  var i = 0

  while (i < text.length) {
    var rest = text.slice(i)

    var isComment = false
    for (var c = 0; c < comments.length; c++) {
      if (rest.indexOf(comments[c]) === 0) {
        push(spans, "comment", rest)
        i = text.length
        isComment = true
        break
      }
    }
    if (isComment) break

    var ch = text.charAt(i)

    if (ch === "\"" || ch === "'" || ch === "`") {
      var end = i + 1
      while (end < text.length) {
        if (text.charAt(end) === "\\") { end += 2; continue }
        if (text.charAt(end) === ch) { end++; break }
        end++
      }
      push(spans, "string", text.slice(i, end))
      i = end
      continue
    }

    if (/[0-9]/.test(ch)) {
      var numEnd = i
      while (numEnd < text.length && /[0-9a-fA-FxX._]/.test(text.charAt(numEnd))) numEnd++
      push(spans, "number", text.slice(i, numEnd))
      i = numEnd
      continue
    }

    if (/[A-Za-z_$]/.test(ch)) {
      var wordEnd = i
      while (wordEnd < text.length && /[A-Za-z0-9_$]/.test(text.charAt(wordEnd))) wordEnd++
      var word = text.slice(i, wordEnd)
      push(spans, keywords.indexOf(word) !== -1 ? "keyword" : "plain", word)
      i = wordEnd
      continue
    }

    push(spans, "plain", ch)
    i++
  }

  return spans
}

// Returns { lines: [ [span, ...], ... ], truncated } for the first MAX_LINES.
function highlight(text, ext) {
  var family = familyFor(ext)
  var raw = String(text === undefined || text === null ? "" : text).replace(/\r\n/g, "\n")
  var lines = raw.split("\n")
  var truncated = lines.length > MAX_LINES
  var out = []

  for (var i = 0; i < lines.length && i < MAX_LINES; i++) {
    var line = lines[i]
    if (line.length > MAX_LINE_LENGTH) line = line.slice(0, MAX_LINE_LENGTH) + " …"
    out.push(highlightLine(line, family))
  }

  return { lines: out, truncated: truncated, family: family }
}

// Builds Qt rich text. Spaces become non-breaking spaces so a monospace font
// keeps its columns inside Qt's rich-text parser, and every piece is escaped.
function toRichText(lineSpans, palette) {
  var colors = palette || {}
  var parts = []

  for (var i = 0; i < lineSpans.length; i++) {
    var line = lineSpans[i]
    var pieces = []

    for (var j = 0; j < line.length; j++) {
      var span = line[j]
      var text = escapeHtml(span.text).replace(/ /g, "&nbsp;")
      var color = colors[span.type]
      pieces.push(color ? "<span style=\"color:" + color + "\">" + text + "</span>" : text)
    }

    parts.push(pieces.join(""))
  }

  return parts.join("<br>")
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    highlight: highlight,
    highlightLine: highlightLine,
    toRichText: toRichText,
    escapeHtml: escapeHtml,
    familyFor: familyFor,
    MAX_LINES: MAX_LINES
  }
}
