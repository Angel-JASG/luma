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
const PLUGIN = path.join(TMP, "plugin")
const CONFIG = path.join(TMP, "config")
const PLUGIN_THEMES = path.join(PLUGIN, "themes")
const USER_THEMES = path.join(CONFIG, "luma", "themes")

function copyTheme(from, targetRoot, id) {
  const directory = path.join(targetRoot, id)
  fs.mkdirSync(directory, { recursive: true })
  fs.copyFileSync(path.join(ROOT, "themes", from, "theme.jsonc"),
    path.join(directory, "theme.jsonc"))
}

function parse(result) {
  try {
    return { status: result.status, json: JSON.parse(result.stdout), stderr: result.stderr }
  } catch (error) {
    return { status: result.status, json: null, stderr: result.stderr }
  }
}

function run() {
  return parse(spawnSync(process.execPath, [SCRIPT], {
    env: Object.assign({}, process.env, {
      XDG_CONFIG_HOME: CONFIG,
      LUMA_PLUGIN_ROOT: PLUGIN
    }),
    encoding: "utf8"
  }))
}

function runDefaultRoot() {
  const env = Object.assign({}, process.env, { XDG_CONFIG_HOME: CONFIG })
  delete env.LUMA_PLUGIN_ROOT
  return parse(spawnSync(process.execPath, [SCRIPT], { env: env, encoding: "utf8" }))
}

copyTheme("paper", PLUGIN_THEMES, "paper")
copyTheme("nocturne", USER_THEMES, "nocturne")

test("lista temas curados y de usuario", () => {
  const result = run()
  eq(result.status, 0)
  eq(result.json.themes.length, 2)
  const paper = result.json.themes.find(theme => theme.id === "paper")
  const nocturne = result.json.themes.find(theme => theme.id === "nocturne")
  eq(paper.source, "plugin")
  eq(paper.file, path.join(PLUGIN_THEMES, "paper", "theme.jsonc"))
  eq(nocturne.source, "user")
  eq(result.json.errors.length, 0)
})

test("el tema de usuario gana si comparte id", () => {
  const directory = path.join(USER_THEMES, "paper")
  fs.mkdirSync(directory, { recursive: true })
  const raw = fs.readFileSync(path.join(ROOT, "themes", "paper", "theme.jsonc"), "utf8")
    .replace('"name": "Paper"', '"name": "Paper User"')
  fs.writeFileSync(path.join(directory, "theme.jsonc"), raw)
  const result = run()
  const paper = result.json.themes.find(theme => theme.id === "paper")
  eq(paper.source, "user")
  eq(paper.name, "Paper User")
  eq(result.json.themes.length, 2)
})

test("sin LUMA_PLUGIN_ROOT usa los temas del repo", () => {
  const result = runDefaultRoot()
  eq(result.status, 0)
  eq(result.json.themes.some(theme => theme.id === "pixel-art" && theme.source === "plugin"), true)
})

test("un tema inválido se separa sin romper el resto", () => {
  fs.mkdirSync(path.join(USER_THEMES, "roto"), { recursive: true })
  fs.writeFileSync(path.join(USER_THEMES, "roto", "theme.jsonc"), "{ no jsonc")
  const result = run()
  eq(result.status, 0)
  eq(result.json.themes.length, 2)
  eq(result.json.errors.length, 1)
  eq(result.json.errors[0].id, "roto")
  eq(result.json.errors[0].source, "user")
})

fs.rmSync(TMP, { recursive: true, force: true })
summary("themes-list.test.js")
