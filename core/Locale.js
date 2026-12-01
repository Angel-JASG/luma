// Locale resolution. Omarchy owns the display language, but a fresh install
// often has no ~/.config/omarchy/language yet while the system locale is set,
// so Luma falls back to LANG/LC_* before giving up on English.
// Pure JS: exercised by tests/locale.test.js.

function normalize(raw) {
  var value = String(raw || "").trim()
  if (value.length === 0) return ""
  value = value.split(".")[0].split("@")[0]
  var parts = value.split(/[-_]/)
  var language = String(parts[0] || "").toLowerCase()
  if (language.length === 0 || !/^[a-z]{2,3}$/.test(language)) return ""
  if (parts.length > 1) {
    var region = String(parts[1] || "").toUpperCase()
    if (/^[A-Z0-9]{2,3}$/.test(region)) return language + "-" + region
  }
  return language
}

function baseCode(code) {
  var value = normalize(code)
  if (value.length === 0) return "en"
  return value.split("-")[0]
}

// Order of trust: the language picked in Omarchy, then LC_ALL, LC_MESSAGES and
// LANG. The first one that yields a usable code wins.
function pickLanguage(omarchyCode, lang, lcAll, lcMessages) {
  var fromOmarchy = normalize(omarchyCode)
  if (fromOmarchy.length > 0) return fromOmarchy

  var candidates = [lcAll, lcMessages, lang]
  for (var i = 0; i < candidates.length; i++) {
    var code = normalize(candidates[i])
    if (code.length > 0) return code
  }
  return "en"
}

// The catalog files Luma reads, in fallback order: English, base language,
// then the exact code. Missing files simply contribute nothing.
function catalogCodes(code) {
  var full = normalize(code) || "en"
  var base = baseCode(full)
  var out = ["en"]
  if (base !== "en") out.push(base)
  if (full !== "en" && full !== base) out.push(full)
  return out
}

// Most specific catalog first; the first catalog that carries the key wins so a
// translation never gets shadowed by the English fallback. Plural entries
// resolve to their "other" form; callers that need plurals ask for them
// elsewhere.
function translate(catalogs, key, fallback) {
  for (var i = 0; i < catalogs.length; i++) {
    var catalog = catalogs[i]
    if (!catalog) continue
    var value = catalog[key]
    if (value && typeof value === "object") value = value.other
    if (typeof value === "string" && value.length > 0) return value
  }
  return fallback === undefined ? key : fallback
}
