// Pure greeting logic. No QML imports: this file runs unchanged in node for tests.

// "angel-flores" -> "Angel Flores". Keeps the rest of the string as typed.
function displayName(raw) {
  var value = String(raw || "").trim()
  if (value.length === 0) return ""
  var words = value.split(/[-_. ]+/)
  var out = []
  for (var i = 0; i < words.length; i++) {
    var word = words[i]
    if (word.length === 0) continue
    out.push(word.charAt(0).toUpperCase() + word.slice(1))
  }
  return out.join(" ")
}

// Bucket the hour into one of the four greeting keys. The cut-offs are the
// ones a person would use: morning until noon, afternoon until 19:00.
function greetingKey(hour) {
  var h = Number(hour)
  if (!isFinite(h)) h = 12
  h = Math.floor(((h % 24) + 24) % 24)
  if (h < 6) return "night"
  if (h < 12) return "morning"
  if (h < 19) return "afternoon"
  return "evening"
}

// "Buenas tardes, Angel Flores" — filled here instead of through QString.arg so
// the same function is exercised by the node tests. Without a name the greeting
// stands alone instead of showing a stray %1.
function greetingText(prefix, name) {
  var label = String(prefix || "")
  var who = String(name || "")
  if (who.length === 0) return label.replace(/,\s*%1/, "").replace(/%1/g, "").trim()
  return label.replace("%1", who)
}
