#!/usr/bin/env node

// Verifica el oráculo `core/` en Node contra los vectores dorados congelados.
// F3 (Rust) debe reproducir estos mismos archivos sin regenerarlos.

const fs = require("fs")
const path = require("path")
const { test, eq, summary } = require("./harness")
const { lib, resolve } = require("../contract/resolve")

const DIR = path.join(__dirname, "..", "contract", "vectors")
const files = fs.readdirSync(DIR).filter(name => name.endsWith(".json")).sort()

for (const file of files) {
  test("vector " + file, () => {
    const group = JSON.parse(fs.readFileSync(path.join(DIR, file), "utf8"))
    const sandbox = lib(group.module)
    for (const entry of group.cases) {
      if (!(entry.fn in sandbox)) throw new Error(entry.fn + ": símbolo inexistente")
      const fn = sandbox[entry.fn]
      const actual = typeof fn === "function" ? fn.apply(null, resolve(entry.args)) : fn
      eq(actual, entry.expect, file + ":" + entry.name)
    }
  })
}

summary("vectores dorados")
