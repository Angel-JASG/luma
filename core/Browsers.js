// Browser choice for private windows. Pure: receives the preferred browser and
// the list found at startup, returns an argv array or null. No shell involved.

var FLAGS = {
  "brave": "--incognito",
  "brave-browser": "--incognito",
  "chromium": "--incognito",
  "google-chrome": "--incognito",
  "firefox": "--private-window"
}

function privateCommand(url, preferred, browsers) {
  var name = String(preferred || "").replace(/\.desktop$/, "")
  var list = (browsers || []).slice()
  if (FLAGS[name]) list.unshift(name)

  for (var i = 0; i < list.length; i++) {
    var candidate = String(list[i])
    if (FLAGS[candidate]) return [candidate, FLAGS[candidate], String(url)]
  }
  return null
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { privateCommand: privateCommand, FLAGS: FLAGS }
}
