#!/usr/bin/env node

// Lista los temas JSONC disponibles para Ajustes: los curados del plugin y los
// del usuario. El tema de usuario gana si comparte id con uno curado. Salida:
// {"themes":[{id,name,theme,source,file}],"errors":[{id,source,error}]}

const fs = require("fs")
const os = require("os")
const path = require("path")
const { readTheme } = require("./theme-file.js")

const ROOT = process.env.LUMA_PLUGIN_ROOT
  ? path.resolve(process.env.LUMA_PLUGIN_ROOT)
  : path.resolve(__dirname, "..")

function configHome() {
  const configured = process.env.XDG_CONFIG_HOME
  if (configured && path.isAbsolute(configured)) return configured
  const home = process.env.HOME || os.homedir()
  return path.join(path.isAbsolute(home) ? home : os.homedir(), ".config")
}

function themeFiles(directory) {
  if (!directory || !fs.existsSync(directory)) return []
  const entries = fs.readdirSync(directory, { withFileTypes: true })
    .filter(entry => entry.isDirectory())
    .map(entry => entry.name)
    .sort()
  return entries.map(id => path.join(directory, id, "theme.jsonc"))
    .filter(file => fs.existsSync(file))
}

function main() {
  const userRoot = path.join(configHome(), "luma", "themes")
  const themes = {}
  const errors = []

  // Los curados van primero; el usuario se procesa después y reemplaza el id.
  const roots = [
    { source: "plugin", directory: path.join(ROOT, "themes") },
    { source: "user", directory: userRoot }
  ]

  for (const root of roots) {
    for (const file of themeFiles(root.directory)) {
      const id = path.basename(path.dirname(file))
      const result = readTheme(file, { requireDir: true })
      if (!result.ok) {
        errors.push({ id: id, source: root.source, error: result.error })
        continue
      }
      themes[result.id] = {
        id: result.id,
        name: result.theme.name,
        theme: result.theme,
        source: root.source,
        file: file
      }
    }
  }

  const ordered = Object.keys(themes).sort().map(id => themes[id])
  console.log(JSON.stringify({ themes: ordered, errors: errors }))
}

main()
