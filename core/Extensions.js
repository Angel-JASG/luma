// Manifiesto y resultados de extensiones. La extensión es código y corre en un
// proceso Node aparte; este módulo solo valida datos y permisos declarados.

var API_VERSION = 1
var ID = /^[a-z0-9][a-z0-9._-]*$/
var PERMISSIONS = ["files", "process"]

function isObject(value) {
  return !!value && typeof value === "object" && !Array.isArray(value)
}

function fail(error) {
  return { ok: false, error: error, manifest: null }
}

function validateManifest(manifest) {
  if (!isObject(manifest)) return fail("extension.json debe ser un objeto")
  if (manifest.apiVersion !== API_VERSION) return fail("apiVersion debe ser " + API_VERSION)
  if (typeof manifest.id !== "string" || !ID.test(manifest.id)) return fail("id inválido")
  if (typeof manifest.title !== "string" || manifest.title.length === 0 || manifest.title.length > 120)
    return fail("title inválido")
  if (manifest.permissions === undefined) manifest.permissions = []
  if (!Array.isArray(manifest.permissions)) return fail("permissions debe ser un array")
  if (manifest.permissions.length > PERMISSIONS.length) return fail("demasiados permisos")
  for (var i = 0; i < manifest.permissions.length; i++) {
    if (PERMISSIONS.indexOf(manifest.permissions[i]) === -1)
      return fail("permiso no permitido: " + manifest.permissions[i])
  }
  return {
    ok: true,
    error: "",
    manifest: {
      apiVersion: API_VERSION,
      id: manifest.id,
      title: manifest.title,
      permissions: manifest.permissions.slice()
    }
  }
}

function validateItem(item) {
  if (!isObject(item)) return { ok: false, error: "el resultado debe ser un objeto" }
  if (typeof item.title !== "string" || item.title.length === 0 || item.title.length > 200)
    return { ok: false, error: "title inválido" }
  if (item.item !== undefined) {
    var encoded
    try {
      encoded = JSON.stringify(item.item)
    } catch (error) {
      return { ok: false, error: "item no serializable" }
    }
    if (typeof encoded !== "string" || encoded.length > 8192)
      return { ok: false, error: "item demasiado grande" }
  }
  var strings = ["subtitle", "value"]
  for (var i = 0; i < strings.length; i++) {
    var key = strings[i]
    if (item[key] !== undefined && (typeof item[key] !== "string" || item[key].length > 2000))
      return { ok: false, error: key + " inválido" }
  }
  return { ok: true, error: "" }
}

function validateRows(rows) {
  if (!Array.isArray(rows)) return { ok: false, error: "onQuery debe devolver un array" }
  if (rows.length > 32) return { ok: false, error: "demasiados resultados" }
  for (var i = 0; i < rows.length; i++) {
    var checked = validateItem(rows[i])
    if (!checked.ok) return { ok: false, error: "rows[" + i + "]: " + checked.error }
  }
  return { ok: true, error: "" }
}

function validateCommands(commands, Command) {
  if (commands === undefined) return { ok: true, error: "", commands: [] }
  if (!Array.isArray(commands)) return { ok: false, error: "commands debe ser un array", commands: [] }
  if (commands.length > 32) return { ok: false, error: "demasiados comandos", commands: [] }
  var out = []
  for (var i = 0; i < commands.length; i++) {
    var checked = Command.validateCommand(commands[i])
    if (!checked.ok) return { ok: false, error: "commands[" + i + "]: " + checked.error, commands: [] }
    out.push({
      keyword: commands[i].keyword,
      title: commands[i].title,
      argv: commands[i].argv.slice()
    })
  }
  return { ok: true, error: "", commands: out }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    API_VERSION: API_VERSION,
    PERMISSIONS: PERMISSIONS,
    validateManifest: validateManifest,
    validateItem: validateItem,
    validateRows: validateRows,
    validateCommands: validateCommands
  }
}
