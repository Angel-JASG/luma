#!/usr/bin/env node
// node tests/themes-index.test.js

const fs = require("fs")
const path = require("path")
const { spawnSync } = require("child_process")
const { test, eq, summary } = require("./harness")

const ROOT = path.join(__dirname, "..")
const SCRIPT = path.join(ROOT, "scripts", "themes-index.js")
const INDEX = path.join(ROOT, "themes", "index.json")

test("el índice de temas existe y es JSON", () => {
  eq(fs.existsSync(INDEX), true)
  const parsed = JSON.parse(fs.readFileSync(INDEX, "utf8"))
  eq(parsed.version, 1)
  eq(Array.isArray(parsed.themes), true)
})

test("el índice está sincronizado con themes/", () => {
  const result = spawnSync(process.execPath, [SCRIPT, "--check"], { encoding: "utf8" })
  eq(result.status, 0, result.stderr || result.stdout)
})

test("el índice trae los trece temas curados", () => {
  const parsed = JSON.parse(fs.readFileSync(INDEX, "utf8"))
  eq(parsed.themes.length, 13)
  eq(parsed.themes.some(theme => theme.id === "hacker"), true)
  eq(parsed.themes.some(theme => theme.id === "liquid-prism"), true)
})

summary("themes-index.test.js")
