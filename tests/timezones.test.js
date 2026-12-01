#!/usr/bin/env node
// node tests/timezones.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Timezones = loadLibrary("core/Timezones.js")

test("ciudades en español y en inglés", () => {
  eq(Timezones.parse("time Tokyo").zone, "Asia/Tokyo")
  eq(Timezones.parse("hora tokio").zone, "Asia/Tokyo")
  eq(Timezones.parse("time nueva york").zone, "America/New_York")
  eq(Timezones.parse("hora cdmx").zone, "America/Mexico_City")
})

test("ciudades con espacio", () => {
  eq(Timezones.parse("time buenos aires").zone, "America/Argentina/Buenos_Aires")
})

test("lo que no es una hora no entra", () => {
  eq(Timezones.parse("Tokio"), null)
  eq(Timezones.parse("time Atlantis"), null)
  eq(Timezones.parse("timeout"), null)
})

summary("timezones.test.js")
