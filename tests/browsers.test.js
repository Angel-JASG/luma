#!/usr/bin/env node
// node tests/browsers.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Browsers = loadLibrary("core/Browsers.js")

test("el navegador preferido gana aunque no esté primero", () => {
  const argv = Browsers.privateCommand("https://x.dev", "firefox", ["brave", "firefox"])
  eq(argv[0], "firefox")
  eq(argv[1], "--private-window")
  eq(argv[2], "https://x.dev")
})

test("un .desktop se normaliza", () => {
  const argv = Browsers.privateCommand("https://x.dev", "brave-browser.desktop", [])
  eq(argv[0], "brave-browser")
  eq(argv[1], "--incognito")
})

test("sin preferido usa el primero conocido", () => {
  const argv = Browsers.privateCommand("https://x.dev", "", ["desconocido", "chromium"])
  eq(argv[0], "chromium")
  eq(argv[1], "--incognito")
})

test("el preferido ya presente no se duplica", () => {
  const argv = Browsers.privateCommand("https://x.dev", "firefox", ["firefox", "brave"])
  eq(argv[0], "firefox")
  eq(argv.length, 3)
})

test("sin navegador conocido devuelve null", () => {
  eq(Browsers.privateCommand("https://x.dev", "desconocido", ["otro"]), null)
  eq(Browsers.privateCommand("https://x.dev", "", []), null)
  eq(Browsers.privateCommand("https://x.dev", "", null), null)
  eq(Browsers.privateCommand("https://x.dev", "", undefined), null)
})

summary("browsers.test.js")
