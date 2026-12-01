#!/usr/bin/env node
// node tests/quicklinks.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Quicklinks = loadLibrary("core/Quicklinks.js")

test("parsea el alias y el resto", () => {
  eq(Quicklinks.parse("@github"), { kind: "quicklink", alias: "@github", rest: "" })
  eq(Quicklinks.parse("@gh alpyr/luma").rest, "alpyr/luma")
  eq(Quicklinks.parse("correo@dominio"), null)
})

test("resuelve contra la config", () => {
  const links = { "@github": "https://github.com", "@docs": "https://omarchy.org/manual/" }
  eq(Quicklinks.resolve(Quicklinks.parse("@github"), links), "https://github.com")
  eq(Quicklinks.resolve(Quicklinks.parse("@gh alpyr/luma"), { "@gh": "https://github.com/" }),
    "https://github.com/alpyr%2Fluma")
  eq(Quicklinks.resolve(Quicklinks.parse("@nada"), links), "")
})

test("lista de alias", () => {
  eq(Quicklinks.names({ "@a": "x", "@b": "y" }), ["@a", "@b"])
})

summary("quicklinks.test.js")
