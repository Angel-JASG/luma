// Safe arithmetic evaluator: recursive descent, no eval, no Function, bounded
// length/depth/magnitude. Pure JS so the same code runs in node tests.
//
// Semantics of `%` (documented because it bites): it is a POSTFIX PERCENT,
// x% = x/100. Modulo is `mod(a, b)`. `200 * 10%` is 20, not 10 % 3.

var MAX_LENGTH = 512
var MAX_DEPTH = 32
var MAX_MAGNITUDE = 1e15

var CONSTANTS = { pi: Math.PI, e: Math.E, tau: Math.PI * 2 }

var FUNCTIONS = {
  sqrt: function(v) { return Math.sqrt(v) },
  cbrt: function(v) { return Math.cbrt(v) },
  abs: Math.abs,
  round: Math.round,
  floor: Math.floor,
  ceil: Math.ceil,
  ln: Math.log,
  log: function(v) { return Math.log10(v) },
  log10: function(v) { return Math.log10(v) },
  exp: Math.exp,
  sin: Math.sin,
  cos: Math.cos,
  tan: Math.tan,
  asin: Math.asin,
  acos: Math.acos,
  atan: Math.atan
}

// Cheap gate: only strings that look like mathematics get parsed at all, so a
// file name or a sentence never reaches the evaluator.
function looksLikeExpression(text) {
  var value = String(text || "").trim()
  if (value.length === 0 || value.length > MAX_LENGTH) return false
  if (/[^0-9a-zA-Z+\-*/^%().,\s]/.test(value)) return false

  var hasDigit = /[0-9]/.test(value)
  var hasOperator = /[+\-*/^%]/.test(value)
  var callsFunction = /^[a-z]+\s*\(/i.test(value)
  var isConstant = /^(pi|e|tau)$/i.test(value)

  // No digits and no recognisable call ("ln(e)") is not arithmetic.
  if (!hasDigit && !callsFunction && !isConstant) return false
  return hasDigit || hasOperator || callsFunction || isConstant
}

function tokenize(text) {
  var tokens = []
  var i = 0
  var value = String(text)

  while (i < value.length) {
    var ch = value.charAt(i)

    if (ch === " " || ch === "\t" || ch === "\n") { i++; continue }

    if (/[0-9.]/.test(ch)) {
      var start = i
      while (i < value.length && /[0-9.]/.test(value.charAt(i))) i++
      var number = value.slice(start, i)
      if ((number.match(/\./g) || []).length > 1) return { error: "número inválido: " + number }
      tokens.push({ type: "number", value: Number(number) })
      continue
    }

    if (/[a-zA-Z_]/.test(ch)) {
      var nameStart = i
      while (i < value.length && /[a-zA-Z_0-9]/.test(value.charAt(i))) i++
      tokens.push({ type: "name", value: value.slice(nameStart, i).toLowerCase() })
      continue
    }

    if ("+-*/^%(),".indexOf(ch) !== -1) {
      tokens.push({ type: ch })
      i++
      continue
    }

    return { error: "carácter no válido: " + ch }
  }

  return { tokens: tokens }
}

function Parser(tokens) {
  this.tokens = tokens
  this.index = 0
  this.depth = 0
}

Parser.prototype.peek = function() {
  return this.tokens[this.index] || null
}

Parser.prototype.next = function() {
  return this.tokens[this.index++] || null
}

Parser.prototype.expect = function(type) {
  var token = this.next()
  if (!token || token.type !== type) throw new Error("se esperaba " + type)
  return token
}

Parser.prototype.enter = function() {
  this.depth++
  if (this.depth > MAX_DEPTH) throw new Error("expresión demasiado anidada")
}

Parser.prototype.leave = function() {
  this.depth--
}

Parser.prototype.parseExpression = function() {
  this.enter()
  var value = this.parseTerm()
  for (;;) {
    var token = this.peek()
    if (!token || (token.type !== "+" && token.type !== "-")) break
    this.next()
    var right = this.parseTerm()
    value = token.type === "+" ? value + right : value - right
  }
  this.leave()
  return value
}

Parser.prototype.parseTerm = function() {
  var value = this.parseUnary()
  for (;;) {
    var token = this.peek()
    if (!token || (token.type !== "*" && token.type !== "/")) break
    this.next()
    var right = this.parseUnary()
    if (token.type === "/" && right === 0) throw new Error("división entre cero")
    value = token.type === "*" ? value * right : value / right
  }
  return value
}

Parser.prototype.parseUnary = function() {
  var token = this.peek()
  if (token && token.type === "-") {
    this.next()
    return -this.parseUnary()
  }
  if (token && token.type === "+") {
    this.next()
    return this.parseUnary()
  }
  return this.parsePower()
}

Parser.prototype.parsePower = function() {
  var base = this.parseAtom()
  var token = this.peek()
  if (token && token.type === "^") {
    this.next()
    return Math.pow(base, this.parseUnary())
  }
  return base
}

Parser.prototype.parseAtom = function() {
  var token = this.next()
  if (!token) throw new Error("expresión incompleta")

  var value

  if (token.type === "number") {
    value = token.value
  } else if (token.type === "(") {
    value = this.parseExpression()
    this.expect(")")
  } else if (token.type === "name") {
    var name = token.value
    var open = this.peek()

    if (open && open.type === "(" && (FUNCTIONS[name] || name === "min" || name === "max" || name === "mod" || name === "pow")) {
      this.next()
      var args = [this.parseExpression()]
      while (this.peek() && this.peek().type === ",") {
        this.next()
        args.push(this.parseExpression())
      }
      this.expect(")")
      value = callFunction(name, args)
    } else if (Object.prototype.hasOwnProperty.call(CONSTANTS, name)) {
      value = CONSTANTS[name]
    } else {
      throw new Error("no conozco '" + name + "'")
    }
  } else {
    throw new Error("no esperaba '" + token.type + "'")
  }

  // Postfix units: % is percent, deg/rad convert for trigonometry.
  for (;;) {
    var unit = this.peek()
    if (!unit || unit.type !== "name") break
    if (unit.value === "deg") { this.next(); value = value * Math.PI / 180; continue }
    if (unit.value === "rad") { this.next(); continue }
    if (unit.type === "name" && unit.value === "mod") break
    break
  }

  if (this.peek() && this.peek().type === "%") {
    this.next()
    value = value / 100
  }

  return value
}

function callFunction(name, args) {
  var arity = { min: 2, max: 2, mod: 2, pow: 2 }
  if (arity[name]) {
    if (args.length !== arity[name]) throw new Error(name + " necesita " + arity[name] + " argumentos")
    if (name === "min") return Math.min(args[0], args[1])
    if (name === "max") return Math.max(args[0], args[1])
    if (name === "mod") {
      if (args[1] === 0) throw new Error("mod entre cero")
      return args[0] % args[1]
    }
    if (name === "pow") return Math.pow(args[0], args[1])
  }

  var fn = FUNCTIONS[name]
  if (!fn) throw new Error("no conozco la función '" + name + "'")
  if (args.length !== 1) throw new Error(name + " necesita 1 argumento")
  return fn(args[0])
}

// 15 significant digits, no exponent for everyday magnitudes, no trailing noise.
function format(number) {
  var value = Number(number)
  if (!isFinite(value)) return ""
  if (Math.abs(value) < 1e-12) value = 0
  if (Number.isInteger(value) && Math.abs(value) < 1e15) return String(value)

  var text = value.toPrecision(12)
  if (text.indexOf("e") === -1) {
    text = text.replace(/(\.\d*?)0+$/, "$1").replace(/\.$/, "")
  }
  return text
}

function evaluate(text) {
  var source = String(text === undefined || text === null ? "" : text).trim()
  if (source.length === 0) return { ok: false, error: "nada que calcular" }
  if (source.length > MAX_LENGTH) return { ok: false, error: "expresión demasiado larga" }
  if (!looksLikeExpression(source)) return { ok: false, error: "no parece una operación" }

  var lexed = tokenize(source)
  if (lexed.error) return { ok: false, error: lexed.error }
  if (lexed.tokens.length === 0) return { ok: false, error: "nada que calcular" }

  var parser = new Parser(lexed.tokens)
  var value
  try {
    value = parser.parseExpression()
    if (parser.index !== lexed.tokens.length) throw new Error("sobra texto al final")
  } catch (error) {
    return { ok: false, error: String(error && error.message ? error.message : error) }
  }

  if (!isFinite(value)) return { ok: false, error: "resultado no finito" }
  if (Math.abs(value) > MAX_MAGNITUDE) return { ok: false, error: "resultado fuera de rango" }

  return { ok: true, value: value, text: format(value) }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = { evaluate: evaluate, format: format, looksLikeExpression: looksLikeExpression }
}
