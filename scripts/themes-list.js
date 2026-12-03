#!/usr/bin/env node

// Lista los temas JSONC de usuario para que Ajustes pueda pintarlos.
// Salida: {"themes":[{id,name,theme}],"errors":[{id,error}]}

const fs = require("fs")
const os = require("os")
const path = require("path")
const { readTheme } = require("./theme-file.js")

function configHome() {
  const configured = process.env.XDG_CONFIG_HOME
  if (configured && path.isAbsolute(configured)) return configured
  const home = process.env.HOME || os.homedir()
  return path.join(path.isAbsolute(home) ? home : os.homedir(), ".config")
}

function main() {
  const directory = path.join(configHome(), "luma", "themes")
  const themes = []
  const errors = []
  if (!fs.existsSync(directory)) {
    console.log(JSON.stringify({ themes: themes, errors: errors }))
    return
  }

  const entries = fs.readdirSync(directory, { withFileTypes: true })
    .filter(entry => entry.isDirectory())
    .map(entry => entry.name)
    .sort()

  for (const id of entries) {
    const file = path.join(directory, id, "theme.jsonc")
    if (!fs.existsSync(file)) continue
    const result = readTheme(file, { requireDir: true })
    if (!result.ok) {
      errors.push({ id: id, error: result.error })
      continue
    }
    themes.push({ id: result.id, name: result.theme.name, theme: result.theme })
  }

  console.log(JSON.stringify({ themes: themes, errors: errors }))
}

main()
