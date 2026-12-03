#!/usr/bin/env node
// node tests/themes-list.test.js

const fs = require("fs")
const os = require("os")
const path = require("path")
const { spawnSync } = require("child_process")
const { test, eq, summary } = require("./harness")

const ROOT = path.join(__dirname, "..")
const SCRIPT = path.join(ROOT, "scripts", "themes-list.js")
const TMP = fs.mkdtempSync(path.join(os.tmpdir(), "luma-themes-list-"))
const CONFIG = path.join(TMP, "config")
const THEMES = path.join(CONFIG, "luma", "themes")

function run() {
  const result = spawnSync(process.execPath, [SCRIPT], {
    env: Object.assign({}, process.env, { XDG_CONFIG_HOME: CONFIG }),
    encoding: "utf8"
  })
  try {
    return { status: result.status, json: JSON.parse(result.stdout), stderr: result.stderr }
  } catch (error) {
    return { status: result.status, json: null, stderr: result.stderr }
  }
}

fs.mkdirSync(path.join(THEMES, "paper"), { recursive: true })
fs.copyFileSync(path.join(ROOT, "themes", "paper", "theme.jsonc"),
  path.join(THEMES, "paper", "theme.jsonc"))

test("lista un tema de usuario válido", () => {
  const result = run()
  eq(result.status, 0)
  eq(result.json.themes.length, 1)
  eq(result.json.themes[0].id, "paper")
  eq(result.json.themes[0].name, "Paper")
  eq(result.json.errors.length, 0)
})

test("un tema inválido se separa sin romper el resto", () => {
  fs.mkdirSync(path.join(THEMES, "roto"), { recursive: true })
  fs.writeFileSync(path.join(THEMES, "roto", "theme.jsonc"), "{ no jsonc")
  const result = run()
  eq(result.status, 0)
  eq(result.json.themes.length, 1)
  eq(result.json.errors.length, 1)
  eq(result.json.errors[0].id, "roto")
})

fs.rmSync(TMP, { recursive: true, force: true })
summary("themes-list.test.js")
