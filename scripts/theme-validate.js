#!/usr/bin/env node

// Valida temas JSONC contra theme.schema.json y contra el intérprete real.
// Uso:
//   node scripts/theme-validate.js --all
//   node scripts/theme-validate.js --repo
//   node scripts/theme-validate.js themes/neon/theme.jsonc

const fs = require("fs")
const path = require("path")
const { readTheme } = require("./theme-file.js")

const ROOT = path.resolve(__dirname, "..")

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

function validateFile(file) {
  return readTheme(file, { requireDir: true })
}

function main(argv) {
  let files = []
  const userRoot = configHome() ? path.join(configHome(), "luma", "themes") : ""
  if (argv.indexOf("--repo") !== -1) {
    files = themeFiles(path.join(ROOT, "themes"))
  } else if (argv.indexOf("--all") !== -1) {
    files = themeFiles(path.join(ROOT, "themes"))
      .concat(themeFiles(userRoot))
  } else {
    files = argv.filter(arg => arg !== "--all" && arg !== "--repo")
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
