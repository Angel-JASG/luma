#!/usr/bin/env node

// Valida temas JSONC contra theme.schema.json y contra el intérprete real.
// Uso:
//   node scripts/theme-validate.js --all
//   node scripts/theme-validate.js themes/neon/theme.jsonc

const fs = require("fs")
const path = require("path")
const Jsonc = require("../core/Jsonc.js")
const Schema = require("../core/Schema.js")
const ThemeSpec = require("../core/ThemeSpec.js")
const Themes = require("../core/Themes.js")
const Color = require("../core/Color.js")

const ROOT = path.resolve(__dirname, "..")
const SCHEMA = JSON.parse(fs.readFileSync(path.join(ROOT, "theme.schema.json"), "utf8"))

function configHome() {
  if (process.env.XDG_CONFIG_HOME) return process.env.XDG_CONFIG_HOME
  if (process.env.HOME) return path.join(process.env.HOME, ".config")
  return ""
}

function themeFiles(directory) {
  if (!directory || !fs.existsSync(directory)) return []
  const out = []
  const entries = fs.readdirSync(directory, { withFileTypes: true })
  for (const entry of entries) {
    if (!entry.isDirectory()) continue
    const file = path.join(directory, entry.name, "theme.jsonc")
    if (fs.existsSync(file)) out.push(file)
  }
  return out.sort()
}

function checkShaders(spec, file) {
  const directory = path.dirname(file)
  let base
  try {
    base = fs.realpathSync(directory)
  } catch (error) {
    return "no se pudo resolver el directorio del tema"
  }

  for (const name of Object.keys(spec.shaders || {})) {
    const shader = spec.shaders[name]
    const original = path.resolve(directory, shader.file)
    if (!fs.existsSync(original)) return `shaders.${name}.file no existe: ${shader.file}`
    if (fs.lstatSync(original).isSymbolicLink()) return `shaders.${name}.file es un symlink`

    let target
    try {
      target = fs.realpathSync(original)
    } catch (error) {
      return `shaders.${name}.file no se pudo resolver`
    }
    const relative = path.relative(base, target)
    if (relative.startsWith("..") || path.isAbsolute(relative))
      return `shaders.${name}.file sale del tema`
    if (!fs.lstatSync(target).isFile()) return `shaders.${name}.file no es un archivo`
  }
  return ""
}

function validateFile(file) {
  let raw
  try {
    if (fs.statSync(file).size > 65536)
      return { ok: false, error: "el archivo supera 64 KB" }
    raw = fs.readFileSync(file, "utf8")
  } catch (error) {
    return { ok: false, error: "no se pudo leer: " + error.message }
  }

  const parsed = Jsonc.parse(raw)
  if (!parsed.ok) return { ok: false, error: "JSONC: " + parsed.error }

  const schema = Schema.validate(parsed.value, SCHEMA)
  if (!schema.ok) return { ok: false, error: "esquema: " + schema.error }

  const directory = path.basename(path.dirname(file))
  if (directory !== parsed.value.id)
    return { ok: false, error: "el id debe coincidir con el directorio " + directory }

  const resolved = ThemeSpec.resolve(parsed.value, Themes.THEMES, Color)
  if (!resolved.ok) return { ok: false, error: "intérprete: " + resolved.error }

  const shader = checkShaders(parsed.value, file)
  if (shader) return { ok: false, error: shader }

  return { ok: true, id: resolved.theme.id, theme: resolved.theme }
}

function main(argv) {
  let files = []
  const userRoot = configHome() ? path.join(configHome(), "luma", "themes") : ""
  if (argv.indexOf("--all") !== -1) {
    files = themeFiles(path.join(ROOT, "themes"))
      .concat(themeFiles(userRoot))
  } else {
    files = argv.filter(arg => arg !== "--all")
  }

  if (files.length === 0) {
    console.error("theme validate: no hay temas que validar")
    return 1
  }

  let failed = 0
  const winners = {}
  for (const file of files) {
    const result = validateFile(file)
    if (!result.ok) {
      console.error("FAIL " + path.relative(ROOT, file) + ": " + result.error)
      failed++
      continue
    }
    const isUser = userRoot && (file === userRoot || file.startsWith(userRoot + path.sep))
    if (winners[result.id]) {
      const current = winners[result.id]
      if (isUser && !current.user) {
        console.log("nota " + result.id + ": el tema de usuario reemplaza al del repo")
        winners[result.id] = { file: file, user: true }
      } else if (!isUser && current.user) {
        console.log("nota " + result.id + ": se conserva el tema de usuario")
      } else {
        console.error("FAIL " + path.relative(ROOT, file) + ": id duplicado " + result.id)
        failed++
      }
    } else {
      winners[result.id] = { file: file, user: !!isUser }
    }
  }

  for (const id of Object.keys(winners)) {
    console.log("ok   " + id + " " + path.relative(ROOT, winners[id].file))
  }

  if (failed > 0) {
    console.error("theme validate: " + failed + " tema(s) inválido(s)")
    return 1
  }
  console.log("theme validate: " + Object.keys(winners).length + " tema(s) válido(s)")
  return 0
}

process.exitCode = main(process.argv.slice(2))
