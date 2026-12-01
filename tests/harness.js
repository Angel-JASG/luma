// Tiny node harness. Luma is verified locally: there is no CI, so every pure
// module ships with a plain-node test that runs the production source.

const fs = require("fs")
const path = require("path")
const vm = require("vm")

let passed = 0
let failed = 0

// Quickshell/QML libraries are plain JS; evaluating them in a vm context gives
// their top-level functions as globals without needing a QML engine.
function loadLibrary(relPath) {
  const raw = fs.readFileSync(path.join(__dirname, "..", relPath), "utf8")
  const sandbox = { console: console, Math: Math, JSON: JSON }
  vm.createContext(sandbox)
  vm.runInContext(raw, sandbox, { filename: relPath })
  return sandbox
}

function test(name, fn) {
  try {
    fn()
    passed++
    console.log("ok   " + name)
  } catch (error) {
    failed++
    console.log("FAIL " + name)
    console.log("     " + (error && error.message ? error.message : error))
  }
}

function eq(actual, expected, label) {
  const a = JSON.stringify(actual)
  const b = JSON.stringify(expected)
  if (a !== b) throw new Error((label ? label + ": " : "") + "expected " + b + ", got " + a)
}

function near(actual, expected, tolerance, label) {
  if (Math.abs(Number(actual) - Number(expected)) > tolerance)
    throw new Error((label ? label + ": " : "") + "expected ~" + expected + ", got " + actual)
}

function summary(name) {
  console.log("\n" + name + ": " + passed + " passed, " + failed + " failed")
  if (failed > 0) process.exit(1)
}

module.exports = { loadLibrary, test, eq, near, summary }
