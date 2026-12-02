// Funciones de color del formato de temas. Los colores se guardan como
// {r,g,b,a} con componentes 0..1 y se devuelven como #rrggbb o #aarrggbb.
// Ninguna función ejecuta código: solo parsea texto.

function clamp(value, min, max) {
  return Math.max(min, Math.min(max, value))
}

function byte(value) {
  return Math.round(clamp(Number(value), 0, 1) * 255)
}

function hex2(value) {
  var text = byte(value).toString(16)
  return text.length === 1 ? "0" + text : text
}

function parse(value) {
  var text = String(value === undefined || value === null ? "" : value).trim()
  if (text.length === 0) return null

  if (/^#[0-9a-fA-F]{3}$/.test(text)) {
    return {
      r: parseInt(text.charAt(1) + text.charAt(1), 16) / 255,
      g: parseInt(text.charAt(2) + text.charAt(2), 16) / 255,
      b: parseInt(text.charAt(3) + text.charAt(3), 16) / 255,
      a: 1
    }
  }

  if (/^#[0-9a-fA-F]{6}$/.test(text)) {
    return {
      r: parseInt(text.slice(1, 3), 16) / 255,
      g: parseInt(text.slice(3, 5), 16) / 255,
      b: parseInt(text.slice(5, 7), 16) / 255,
      a: 1
    }
  }

  // Qt usa #aarrggbb; es el formato que devuelve format().
  if (/^#[0-9a-fA-F]{8}$/.test(text)) {
    return {
      r: parseInt(text.slice(3, 5), 16) / 255,
      g: parseInt(text.slice(5, 7), 16) / 255,
      b: parseInt(text.slice(7, 9), 16) / 255,
      a: parseInt(text.slice(1, 3), 16) / 255
    }
  }

  var rgb = /^rgba?\(\s*([0-9.]+)\s*,\s*([0-9.]+)\s*,\s*([0-9.]+)(?:\s*,\s*([0-9.]+)\s*)?\)$/i.exec(text)
  if (!rgb) return null
  var r = Number(rgb[1])
  var g = Number(rgb[2])
  var b = Number(rgb[3])
  var a = rgb[4] === undefined ? 1 : Number(rgb[4])
  if (!isFinite(r) || !isFinite(g) || !isFinite(b) || !isFinite(a)) return null
  return {
    r: clamp(r / 255, 0, 1),
    g: clamp(g / 255, 0, 1),
    b: clamp(b / 255, 0, 1),
    a: clamp(a, 0, 1)
  }
}

function format(color) {
  if (!color) return ""
  if (color.a < 0.999) return "#" + hex2(color.a) + hex2(color.r) + hex2(color.g) + hex2(color.b)
  return "#" + hex2(color.r) + hex2(color.g) + hex2(color.b)
}

function alpha(value) {
  var color = parse(value)
  return color ? color.a : 0
}

function withoutAlpha(value) {
  var color = parse(value)
  return color ? format({ r: color.r, g: color.g, b: color.b, a: 1 }) : ""
}

function withAlpha(value, amount) {
  var color = parse(value)
  if (!color) return ""
  color.a = clamp(Number(amount), 0, 1)
  return format(color)
}

function mix(left, right, amount) {
  var a = parse(left)
  var b = parse(right)
  if (!a || !b) return ""
  var t = clamp(Number(amount), 0, 1)
  return format({
    r: a.r + (b.r - a.r) * t,
    g: a.g + (b.g - a.g) * t,
    b: a.b + (b.b - a.b) * t,
    a: a.a + (b.a - a.a) * t
  })
}

function lighten(value, amount) {
  return mix(value, "#ffffff", amount)
}

function darken(value, amount) {
  return mix(value, "#000000", amount)
}

function equals(left, right) {
  var a = parse(left)
  var b = parse(right)
  if (!a || !b) return false
  return byte(a.r) === byte(b.r) && byte(a.g) === byte(b.g)
    && byte(a.b) === byte(b.b) && byte(a.a) === byte(b.a)
}

function splitArgs(text) {
  var args = []
  var current = ""
  var depth = 0
  for (var i = 0; i < text.length; i++) {
    var ch = text.charAt(i)
    if (ch === "(") depth++
    else if (ch === ")") depth--
    if (ch === "," && depth === 0) {
      args.push(current.trim())
      current = ""
    } else {
      current += ch
    }
  }
  if (current.trim().length > 0) args.push(current.trim())
  return args
}

function resolveColor(expression, lookup, stack, depth) {
  var level = typeof depth === "number" ? depth : 0
  if (level > 64) return null
  var text = String(expression === undefined || expression === null ? "" : expression).trim()
  if (text.length === 0 || text.length > 4096) return null

  var parsed = parse(text)
  if (parsed) return format(parsed)

  var call = /^([a-zA-Z]+)\((.*)\)$/.exec(text)
  if (!call) {
    if (typeof lookup === "function") {
      var variable = lookup(text)
      if (variable !== undefined && variable !== null && String(variable) !== text) {
        if (stack.indexOf(text) !== -1) return null
        stack.push(text)
        var resolved = resolveColor(variable, lookup, stack, level + 1)
        stack.pop()
        return resolved
      }
    }
    return null
  }

  var name = call[1].toLowerCase()
  var args = splitArgs(call[2])
  if (name === "var") {
    if (args.length !== 1 || typeof lookup !== "function") return null
    var value = lookup(args[0])
    if (value === undefined || value === null) return null
    if (stack.indexOf(args[0]) !== -1) return null
    stack.push(args[0])
    var result = resolveColor(value, lookup, stack, level + 1)
    stack.pop()
    return result
  }

  // rgba(color, alpha) es la forma del formato de temas.
  if (name === "rgba" && args.length === 2) {
    var baseColor = resolveColor(args[0], lookup, stack, level + 1)
    var alphaValue = Number(args[1])
    if (!baseColor || !isFinite(alphaValue)) return null
    var parsedBase = parse(baseColor)
    if (!parsedBase) return null
    return format({ r: parsedBase.r, g: parsedBase.g, b: parsedBase.b, a: alphaValue })
  }

  if (name === "rgb" || name === "rgba") {
    if (args.length < 3) return null
    var r = Number(args[0])
    var g = Number(args[1])
    var b = Number(args[2])
    var a = args.length > 3 ? Number(args[3]) : 1
    if (!isFinite(r) || !isFinite(g) || !isFinite(b) || !isFinite(a)) return null
    return format({ r: r / 255, g: g / 255, b: b / 255, a: a })
  }

  if (name === "lighten" || name === "darken") {
    if (args.length !== 2) return null
    var base = resolveColor(args[0], lookup, stack, level + 1)
    var amount = Number(args[1])
    if (!base || !isFinite(amount)) return null
    return name === "lighten" ? lighten(base, amount) : darken(base, amount)
  }

  if (name === "mix") {
    if (args.length !== 3) return null
    var first = resolveColor(args[0], lookup, stack, level + 1)
    var second = resolveColor(args[1], lookup, stack, level + 1)
    var ratio = Number(args[2])
    if (!first || !second || !isFinite(ratio)) return null
    return mix(first, second, ratio)
  }

  return null
}

// Alias con el nombre público: QML expone las funciones de nivel superior.
function resolve(expression, lookup, stack) {
  return resolveColor(expression, lookup, stack)
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    parse: parse,
    format: format,
    alpha: alpha,
    withoutAlpha: withoutAlpha,
    withAlpha: withAlpha,
    mix: mix,
    lighten: lighten,
    darken: darken,
    equals: equals,
    resolve: resolve
  }
}
