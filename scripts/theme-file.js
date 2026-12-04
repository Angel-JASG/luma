#!/usr/bin/env node

// Lee y valida un theme.jsonc con el mismo esquema e intérprete que el resto
// del proyecto. Lo usan la importación y el listado; no ejecuta nada.

const fs = require("fs")
const path = require("path")
const Jsonc = require("../core/Jsonc.js")
const Schema = require("../core/Schema.js")
const ThemeSpec = require("../core/ThemeSpec.js")
const Themes = require("../core/Themes.js")
const Color = require("../core/Color.js")

const ROOT = path.resolve(__dirname, "..")
const SCHEMA = JSON.parse(fs.readFileSync(path.join(ROOT, "theme.schema.json"), "utf8"))
const ID = /^[a-z0-9][a-z0-9._-]*$/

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

function checkBackground(spec, file) {
  const image = spec.background && spec.background.image
  if (!image) return ""
  if (!String(image).startsWith("assets/")) return "background.image debe vivir en assets/"

  const directory = path.dirname(file)
  let base
  try {
    base = fs.realpathSync(directory)
  } catch (error) {
    return "no se pudo resolver el directorio del tema"
  }

  const original = path.resolve(directory, image)
  if (!fs.existsSync(original)) return "background.image no existe: " + image
  if (fs.lstatSync(original).isSymbolicLink()) return "background.image es un symlink"

  let target
  try {
    target = fs.realpathSync(original)
  } catch (error) {
    return "background.image no se pudo resolver"
  }
  const relative = path.relative(base, target)
  if (relative.startsWith("..") || path.isAbsolute(relative))
    return "background.image sale del tema"
  if (!fs.lstatSync(target).isFile()) return "background.image no es un archivo"
  if (fs.statSync(target).size > 8 * 1024 * 1024) return "background.image supera 8 MB"

  const extension = path.extname(target)
  if ([".png", ".jpg", ".jpeg", ".webp", ".avif", ".gif"].indexOf(extension) === -1)
    return "background.image no es una imagen permitida"
  return ""
}

function readTheme(file, options) {
  // requireDir (por defecto true) exige que la carpeta se llame como el id.
  // Devuelve {ok, id, theme, raw} o {ok:false, error}.
  const requireDir = !options || options.requireDir !== false
  let raw
  try {
    const stat = fs.lstatSync(file)
    if (stat.isSymbolicLink()) return { ok: false, error: "el archivo es un symlink" }
    if (!stat.isFile()) return { ok: false, error: "no es un archivo" }

    const fd = fs.openSync(file, fs.constants.O_RDONLY | fs.constants.O_NOFOLLOW | fs.constants.O_NONBLOCK)
    try {
      const buffer = Buffer.alloc(65537)
      const read = fs.readSync(fd, buffer, 0, buffer.length, 0)
      if (read > 65536) return { ok: false, error: "el archivo supera 64 KB" }
      raw = buffer.subarray(0, read).toString("utf8")
    } finally {
      fs.closeSync(fd)
    }
  } catch (error) {
    return { ok: false, error: "no se pudo leer: " + error.message }
  }

  const parsed = Jsonc.parse(raw)
  if (!parsed.ok) return { ok: false, error: "JSONC: " + parsed.error }

  const schema = Schema.validate(parsed.value, SCHEMA)
  if (!schema.ok) return { ok: false, error: "esquema: " + schema.error }

  const id = String(parsed.value.id || "")
  if (!ID.test(id)) return { ok: false, error: "id inválido: " + id }
  const directory = path.basename(path.dirname(path.resolve(file)))
  if (requireDir && directory !== id)
    return { ok: false, error: "el id debe coincidir con el directorio " + directory }

  const resolved = ThemeSpec.resolve(parsed.value, Themes.THEMES, Color)
  if (!resolved.ok) return { ok: false, error: "intérprete: " + resolved.error }

  const shader = checkShaders(parsed.value, file)
  if (shader) return { ok: false, error: shader }

  const background = checkBackground(parsed.value, file)
  if (background) return { ok: false, error: background }

  return { ok: true, id: id, theme: resolved.theme, raw: raw }
}

module.exports = { readTheme: readTheme, checkShaders: checkShaders, checkBackground: checkBackground }
