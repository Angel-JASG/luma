// Validador mínimo de JSON Schema para theme.schema.json. Cubre solo las
// palabras que usa el esquema: type, const, enum, pattern, minimum, maximum,
// minLength, maxLength, minItems, maxItems, items, required, properties,
// additionalProperties y oneOf. No hay $ref ni format.

function isObject(value) {
  return !!value && typeof value === "object" && !Array.isArray(value)
}

function typeOf(value) {
  if (value === null) return "null"
  if (Array.isArray(value)) return "array"
  if (typeof value === "number") return isFinite(value) ? (Math.floor(value) === value ? "integer" : "number") : "number"
  return typeof value
}

function matchesType(value, expected) {
  var actual = typeOf(value)
  if (expected === "number") return actual === "number" || actual === "integer"
  if (expected === "integer") return actual === "integer"
  return actual === expected
}

function check(value, schema, path, errors) {
  if (!isObject(schema)) return
  var label = path.length > 0 ? path : "$"

  if (schema.type !== undefined) {
    var types = Array.isArray(schema.type) ? schema.type : [schema.type]
    var ok = false
    for (var t = 0; t < types.length; t++) if (matchesType(value, types[t])) ok = true
    if (!ok) {
      errors.push(label + ": se esperaba " + types.join(" o "))
      return
    }
  }

  if (schema.const !== undefined && value !== schema.const) {
    errors.push(label + ": debe ser " + JSON.stringify(schema.const))
    return
  }

  if (Array.isArray(schema.enum)) {
    var found = false
    for (var e = 0; e < schema.enum.length; e++) if (value === schema.enum[e]) found = true
    if (!found) {
      errors.push(label + ": valor fuera de " + JSON.stringify(schema.enum))
      return
    }
  }

  if (typeof value === "string") {
    if (typeof schema.pattern === "string" && !(new RegExp(schema.pattern)).test(value))
      errors.push(label + ": no cumple el patrón")
    if (typeof schema.minLength === "number" && value.length < schema.minLength)
      errors.push(label + ": demasiado corto")
    if (typeof schema.maxLength === "number" && value.length > schema.maxLength)
      errors.push(label + ": demasiado largo")
  }

  if (typeof value === "number") {
    if (typeof schema.minimum === "number" && value < schema.minimum)
      errors.push(label + ": menor que " + schema.minimum)
    if (typeof schema.maximum === "number" && value > schema.maximum)
      errors.push(label + ": mayor que " + schema.maximum)
  }

  if (Array.isArray(value)) {
    if (typeof schema.minItems === "number" && value.length < schema.minItems)
      errors.push(label + ": pocos elementos")
    if (typeof schema.maxItems === "number" && value.length > schema.maxItems)
      errors.push(label + ": demasiados elementos")
    if (schema.items) {
      for (var i = 0; i < value.length; i++)
        check(value[i], schema.items, label + "[" + i + "]", errors)
    }
  }

  if (isObject(value)) {
    if (Array.isArray(schema.required)) {
      for (var r = 0; r < schema.required.length; r++) {
        if (!Object.prototype.hasOwnProperty.call(value, schema.required[r]))
          errors.push(label + ": falta " + schema.required[r])
      }
    }
    var properties = isObject(schema.properties) ? schema.properties : {}
    for (var key in value) {
      if (Object.prototype.hasOwnProperty.call(properties, key)) {
        check(value[key], properties[key], label + "." + key, errors)
      } else if (schema.additionalProperties === false) {
        errors.push(label + ": propiedad no permitida " + key)
      } else if (isObject(schema.additionalProperties)) {
        check(value[key], schema.additionalProperties, label + "." + key, errors)
      }
    }
  }

  if (Array.isArray(schema.oneOf)) {
    var matches = 0
    for (var o = 0; o < schema.oneOf.length; o++) {
      var local = []
      check(value, schema.oneOf[o], label, local)
      if (local.length === 0) matches++
    }
    if (matches !== 1) errors.push(label + ": debe cumplir exactamente una variante")
  }
}

function validate(value, schema) {
  var errors = []
  check(value, schema, "", errors)
  return { ok: errors.length === 0, errors: errors, error: errors[0] || "" }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { validate: validate, typeOf: typeOf }
}
