// "time Tokyo" / "hora tokio": resolves a city to an IANA zone. The clock itself
// is read with `date` and TZ, never computed here.

var ZONES = {
  tokyo: "Asia/Tokyo", tokio: "Asia/Tokyo",
  madrid: "Europe/Madrid", barcelona: "Europe/Madrid",
  london: "Europe/London", londres: "Europe/London",
  paris: "Europe/Paris", paris2: "Europe/Paris", "parís": "Europe/Paris",
  berlin: "Europe/Berlin", berlín: "Europe/Berlin",
  rome: "Europe/Rome", roma: "Europe/Rome",
  lisbon: "Europe/Lisbon", lisboa: "Europe/Lisbon",
  moscow: "Europe/Moscow", moscú: "Europe/Moscow", moscu: "Europe/Moscow",
  "new york": "America/New_York", nyc: "America/New_York", "nueva york": "America/New_York",
  "los angeles": "America/Los_Angeles", la: "America/Los_Angeles",
  chicago: "America/Chicago", denver: "America/Denver",
  "mexico city": "America/Mexico_City", cdmx: "America/Mexico_City",
  monterrey: "America/Monterrey", guadalajara: "America/Mexico_City",
  bogota: "America/Bogota", bogotá: "America/Bogota",
  lima: "America/Lima", santiago: "America/Santiago", "buenos aires": "America/Argentina/Buenos_Aires",
  "sao paulo": "America/Sao_Paulo", "são paulo": "America/Sao_Paulo",
  toronto: "America/Toronto", vancouver: "America/Vancouver",
  "san francisco": "America/Los_Angeles", seattle: "America/Los_Angeles",
  miami: "America/New_York", "ciudad de mexico": "America/Mexico_City",
  dubai: "Asia/Dubai", "abu dhabi": "Asia/Dubai",
  delhi: "Asia/Kolkata", mumbai: "Asia/Kolkata", india: "Asia/Kolkata",
  singapore: "Asia/Singapore", singapur: "Asia/Singapore",
  shanghai: "Asia/Shanghai", pekin: "Asia/Shanghai", beijing: "Asia/Shanghai",
  seoul: "Asia/Seoul", seul: "Asia/Seoul",
  sydney: "Australia/Sydney", sidney: "Australia/Sydney", melbourne: "Australia/Melbourne",
  auckland: "Pacific/Auckland", honolulu: "Pacific/Honolulu",
  cairo: "Africa/Cairo", elcairo: "Africa/Cairo", lagos: "Africa/Lagos",
  johannesburg: "Africa/Johannesburg", nairobi: "Africa/Nairobi",
  utc: "UTC", gmt: "UTC", zulu: "UTC"
}

function parse(text) {
  var match = String(text || "").trim().match(/^(?:hora|time|tz)\s+(.+)$/i)
  if (!match) return null

  var city = match[1].trim().toLowerCase()
  var zone = ZONES[city]
  if (!zone) return null

  return { kind: "time", city: match[1].trim(), zone: zone }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { parse: parse, ZONES: ZONES }
}
