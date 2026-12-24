#!/usr/bin/env node

// Genera los vectores dorados desde el oráculo actual (`core/` en Node).
// `node contract/generate-vectors.js` reescribe contract/vectors/ de forma
// intencional; `--check` comprueba que los archivos congelados no desfasaron.
// F3 debe reproducirlos sin regenerarlos.

const fs = require("fs")
const path = require("path")
const { lib, resolve } = require("./resolve")
const { CASES } = require("./cases")

const OUT = path.join(__dirname, "vectors")
const CHECK = process.argv.indexOf("--check") !== -1

function checkJsonSafe(value, label, seen) {
  if (value === undefined) throw new Error(label + ": devuelve undefined")
  if (typeof value === "function") throw new Error(label + ": devuelve una función")
  if (typeof value === "number" && !isFinite(value)) throw new Error(label + ": número no finito")
  if (value && typeof value === "object") {
    if (seen.has(value)) return
    seen.add(value)
    for (const key of Object.keys(value)) checkJsonSafe(value[key], label + "." + key, seen)
  }
}

const bodies = {}
let count = 0

for (const group of CASES) {
  const sandbox = lib(group.module)
  const cases = group.cases.map(entry => {
    const label = group.file + ":" + entry.name
    if (!(entry.fn in sandbox)) throw new Error(label + ": símbolo inexistente")
    const fn = sandbox[entry.fn]
    const actual = typeof fn === "function" ? fn.apply(null, resolve(entry.args)) : fn
    checkJsonSafe(actual, label, new Set())
    count++
    return { name: entry.name, fn: entry.fn, args: entry.args, expect: actual }
  })
  bodies[group.file] = JSON.stringify({ module: group.module, cases: cases }, null, 2) + "\n"
}

if (!CHECK) fs.mkdirSync(OUT, { recursive: true })

const onDisk = fs.existsSync(OUT) ? fs.readdirSync(OUT).filter(n => n.endsWith(".json")).sort() : []
const expected = Object.keys(bodies).sort()
let fails = 0

for (const file of expected) {
  const target = path.join(OUT, file)
  if (!CHECK) {
    fs.writeFileSync(target, bodies[file])
    continue
  }
  if (onDisk.indexOf(file) === -1) {
    console.log("FAIL falta " + file)
    fails++
  } else if (fs.readFileSync(target, "utf8") !== bodies[file]) {
    console.log("FAIL desfasado " + file + " (regenerar con generate-vectors.js)")
    fails++
  }
}

if (CHECK) {
  for (const file of onDisk) {
    if (expected.indexOf(file) === -1) {
      console.log("FAIL sobra " + file)
      fails++
    }
  }
  if (fails > 0) process.exit(1)
  console.log("vectores: " + count + " caso(s) en " + expected.length + " módulo(s) al día")
} else {
  console.log("vectores: " + count + " caso(s) en " + expected.length + " módulo(s)")
}
