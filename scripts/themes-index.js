#!/usr/bin/env node

// Genera themes/index.json con los temas curados ya resueltos. Luma lo lee con
// FileView cuando `node` no está disponible: la galería no puede depender de un
// runtime externo para enseñar los temas que vienen con el plugin.
//
// Uso:
//   node scripts/themes-index.js          # reescribe el índice
//   node scripts/themes-index.js --check  # falla si el índice está desfasado

const fs = require("fs")
const path = require("path")
const { readTheme } = require("./theme-file.js")

const ROOT = path.resolve(__dirname, "..")
const THEMES = path.join(ROOT, "themes")
const OUTPUT = path.join(THEMES, "index.json")

function build() {
  const entries = fs.readdirSync(THEMES, { withFileTypes: true })
    .filter(entry => entry.isDirectory())
    .map(entry => entry.name)
    .sort()

  const themes = []
  const errors = []
  for (const id of entries) {
    const file = path.join(THEMES, id, "theme.jsonc")
    if (!fs.existsSync(file)) continue
    const result = readTheme(file, { requireDir: true })
    if (!result.ok) {
      errors.push({ id: id, error: result.error })
      continue
    }
    themes.push({
      id: result.id,
      name: result.theme.name,
      source: "plugin",
      theme: result.theme
    })
  }

  if (errors.length > 0)
    throw new Error("temas inválidos: " + JSON.stringify(errors))

  return JSON.stringify({ version: 1, themes: themes }, null, 2) + "\n"
}

function main() {
  const check = process.argv.includes("--check")
  let next
  try {
    next = build()
  } catch (error) {
    console.error("themes-index:", error.message)
    process.exit(1)
  }

  if (check) {
    const current = fs.existsSync(OUTPUT) ? fs.readFileSync(OUTPUT, "utf8") : ""
    if (current !== next) {
      console.error("themes-index: themes/index.json está desfasado; ejecuta:")
      console.error("  node scripts/themes-index.js")
      process.exit(1)
    }
    console.log("themes-index: índice al día")
    return
  }

  try {
    if (fs.lstatSync(OUTPUT).isSymbolicLink())
      throw new Error("themes/index.json es un symlink")
  } catch (error) {
    if (error.code !== "ENOENT") throw error
  }

  const temp = OUTPUT + ".tmp." + process.pid
  fs.writeFileSync(temp, next)
  fs.renameSync(temp, OUTPUT)
  console.log("themes-index: escrito " + OUTPUT)
}

main()
