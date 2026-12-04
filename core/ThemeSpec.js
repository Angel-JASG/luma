// Intérprete del formato declarativo de temas. No ejecuta código: valida el
// objeto, resuelve variables y funciones de color, y devuelve un tema plano
// compatible con Themes.resolve.

var API_VERSION = 1
var ID = /^[a-z0-9][a-z0-9._-]*$/
var COLOR = /^(#([0-9a-fA-F]{3}|[0-9a-fA-F]{6}|[0-9a-fA-F]{8})|(rgba?|lighten|darken|mix|var)\(.+\))$/
var SHADER = /^shaders\/(?!.*\.\.)[A-Za-z0-9._/-]+\.frag$/
var PART_NAMES = ["panel", "list", "field", "row", "row.selected", "preview", "settings"]
var ENTRANCE = ["fade", "rise", "scale", "fall", "shrink", "pop", "slide-left", "slide-right", "none"]
var BORDER_STYLES = ["hairline", "soft", "double", "dashed", "dotted", "none"]
var LOOPS = ["once", "pulse", "infinite"]
var FALLBACKS = ["none", "static"]
var ROOT_KEYS = ["apiVersion", "id", "name", "extends", "vars", "palette",
  "typography", "geometry", "parts", "animations", "transitions", "shaders", "background"]
var BACKGROUND_KEYS = ["image", "fit", "position", "opacity", "blur", "dim", "tint",
  "motion", "speed", "animated", "effect"]
var BACKGROUND_EFFECT_KEYS = ["type", "color", "opacity", "speed", "density"]
var BACKGROUND_IMAGE = /^assets\/(?!.*\.\.)[A-Za-z0-9._/-]+\.(png|jpe?g|webp|avif|gif)$/
var BACKGROUND_FITS = ["cover", "contain", "tile", "stretch"]
var BACKGROUND_POSITIONS = ["center", "top", "bottom", "left", "right"]
var BACKGROUND_MOTIONS = ["none", "fixed", "parallax", "kenburns"]
var BACKGROUND_EFFECTS = ["matrix", "scanlines"]
var PART_KEYS = ["background", "border", "text", "muted"]
var PANEL_KEYS = PART_KEYS.concat(["specular", "bevel", "volume", "sheen", "sweep", "stripe", "borderGradient"])
var BORDER_KEYS = ["color", "width", "inset", "style", "glow"]
var GLOW_KEYS = ["color", "radius", "opacity"]
var BORDER_GRADIENT_KEYS = ["colors", "speed", "glow"]
var ANIMATION_KEYS = ["entrance", "exit", "duration", "selection", "stagger", "border", "actions"]
var ANIMATION_BORDER_KEYS = ["keyframes", "loop", "duration", "fallback"]
var FX_EFFECTS = ["none", "pulse", "glow", "flash", "shake"]
var FX_EVENT = /^[a-z][a-z0-9-]{0,24}$/
var ACTION_KEYS = ["effect", "duration", "intensity", "color"]
var TYPOGRAPHY_KEYS = ["family", "size", "rowSize", "lineHeight", "effect", "effectColor"]

function own(object, key) {
  return Object.prototype.hasOwnProperty.call(object || {}, key)
}

function isObject(value) {
  return !!value && typeof value === "object" && !Array.isArray(value)
}

function fail(error) {
  return { ok: false, error: error }
}

function reserved(key) {
  return key === "__proto__" || key === "constructor" || key === "prototype"
}

function validColor(value) {
  return typeof value === "string" && value.length <= 512 && COLOR.test(value)
}

function inRange(value, min, max) {
  return typeof value === "number" && isFinite(value) && value >= min && value <= max
}

function rejectUnknown(object, allowed, label) {
  for (var key in object) {
    if (allowed.indexOf(key) === -1) return label + ": propiedad no permitida " + key
  }
  return ""
}

function validate(spec) {
  if (!isObject(spec)) return fail("el tema debe ser un objeto")
  var unknown = rejectUnknown(spec, ROOT_KEYS, "tema")
  if (unknown) return fail(unknown)
  if (spec.apiVersion !== API_VERSION) return fail("apiVersion debe ser " + API_VERSION)
  if (typeof spec.id !== "string" || !ID.test(spec.id)) return fail("id inválido")
  if (spec.name !== undefined && typeof spec.name !== "string") return fail("name debe ser texto")
  if (spec.extends !== undefined && (typeof spec.extends !== "string" || !ID.test(spec.extends)))
    return fail("extends inválido")

  if (spec.vars !== undefined) {
    if (!isObject(spec.vars)) return fail("vars debe ser un objeto")
    for (var key in spec.vars) {
      if (reserved(key)) return fail("vars: clave reservada " + key)
      var value = spec.vars[key]
      if (typeof value !== "string" && typeof value !== "number" && typeof value !== "boolean")
        return fail("vars." + key + " debe ser texto, número o booleano")
    }
  }

  if (!isObject(spec.palette)) return fail("palette es obligatorio")
  var paletteUnknown = rejectUnknown(spec.palette, ["canvas", "ink", "accent", "muted", "selection", "danger"], "palette")
  if (paletteUnknown) return fail(paletteUnknown)
  var requiredColors = ["canvas", "ink", "accent"]
  for (var c = 0; c < requiredColors.length; c++) {
    var name = requiredColors[c]
    if (!validColor(spec.palette[name])) return fail("palette." + name + " no es un color")
  }
  var optionalColors = ["muted", "selection", "danger"]
  for (var o = 0; o < optionalColors.length; o++) {
    var optional = optionalColors[o]
    if (spec.palette[optional] !== undefined && !validColor(spec.palette[optional]))
      return fail("palette." + optional + " no es un color")
  }

  if (spec.typography !== undefined) {
    if (!isObject(spec.typography)) return fail("typography debe ser un objeto")
    var typeUnknown = rejectUnknown(spec.typography, TYPOGRAPHY_KEYS, "typography")
    if (typeUnknown) return fail(typeUnknown)
    if (spec.typography.family !== undefined && typeof spec.typography.family !== "string")
      return fail("typography.family debe ser texto")
    if (spec.typography.size !== undefined && !inRange(spec.typography.size, 8, 32))
      return fail("typography.size fuera de rango")
    if (spec.typography.rowSize !== undefined && !inRange(spec.typography.rowSize, 8, 32))
      return fail("typography.rowSize fuera de rango")
    if (spec.typography.lineHeight !== undefined && !inRange(spec.typography.lineHeight, 0.8, 2.5))
      return fail("typography.lineHeight fuera de rango")
    if (spec.typography.effect !== undefined
      && ["none", "outline", "raised", "sunken"].indexOf(spec.typography.effect) === -1)
      return fail("typography.effect inválido")
    if (spec.typography.effectColor !== undefined && !validColor(spec.typography.effectColor))
      return fail("typography.effectColor no es un color")
  }

  if (spec.geometry !== undefined) {
    if (!isObject(spec.geometry)) return fail("geometry debe ser un objeto")
    var geometryUnknown = rejectUnknown(spec.geometry, ["radius", "rowRadius", "borderWidth", "inset", "spacing", "fieldRadius", "fieldHeight", "listRadius", "listPadding", "previewPadding", "rowJoin", "rowGap"], "geometry")
    if (geometryUnknown) return fail(geometryUnknown)
    if (spec.geometry.rowJoin !== undefined
      && ["separate", "joined"].indexOf(spec.geometry.rowJoin) === -1)
      return fail("geometry.rowJoin inválido")
    var ranges = { radius: [0, 64], rowRadius: [0, 32], borderWidth: [0, 8], inset: [0, 16], spacing: [0, 32], fieldRadius: [0, 64], fieldHeight: [24, 120], listRadius: [0, 64], listPadding: [0, 16], previewPadding: [0, 32], rowGap: [0, 12] }
    for (var g in ranges) {
      if (spec.geometry[g] === undefined) continue
      if (!inRange(spec.geometry[g], ranges[g][0], ranges[g][1]))
        return fail("geometry." + g + " fuera de rango")
      if (Math.floor(Number(spec.geometry[g])) !== Number(spec.geometry[g]))
        return fail("geometry." + g + " debe ser entero")
    }
  }

  if (spec.parts !== undefined) {
    if (!isObject(spec.parts)) return fail("parts debe ser un objeto")
    var partsUnknown = rejectUnknown(spec.parts, PART_NAMES, "parts")
    if (partsUnknown) return fail(partsUnknown)
    for (var p = 0; p < PART_NAMES.length; p++) {
      var partName = PART_NAMES[p]
      var part = spec.parts[partName]
      if (part === undefined) continue
      if (!isObject(part)) return fail("parts." + partName + " debe ser un objeto")
      var partKeys = partName === "list"
        ? ["background", "border", "muted"]
        : (partName === "panel" ? PANEL_KEYS : PART_KEYS)
      var partUnknown = rejectUnknown(part, partKeys, "parts." + partName)
      if (partUnknown) return fail(partUnknown)
      var colors = ["background", "text", "muted"]
      for (var pc = 0; pc < colors.length; pc++) {
        if (part[colors[pc]] !== undefined && !validColor(part[colors[pc]]))
          return fail("parts." + partName + "." + colors[pc] + " no es un color")
      }
      if (partName === "panel") {
        if (part.specular !== undefined && !inRange(part.specular, 0, 1))
          return fail("parts.panel.specular fuera de rango")
        if (part.bevel !== undefined && !inRange(part.bevel, 0, 1))
          return fail("parts.panel.bevel fuera de rango")
        if (part.volume !== undefined && !inRange(part.volume, 0, 1))
          return fail("parts.panel.volume fuera de rango")
        if (part.sweep !== undefined && !inRange(part.sweep, 0, 0.25))
          return fail("parts.panel.sweep fuera de rango")
        if (part.sheen !== undefined && typeof part.sheen !== "boolean")
          return fail("parts.panel.sheen debe ser booleano")
        if (part.stripe !== undefined && !validColor(part.stripe))
          return fail("parts.panel.stripe no es un color")
        if (part.borderGradient !== undefined) {
          if (!isObject(part.borderGradient))
            return fail("parts.panel.borderGradient debe ser un objeto")
          var gradientUnknown = rejectUnknown(part.borderGradient, BORDER_GRADIENT_KEYS, "parts.panel.borderGradient")
          if (gradientUnknown) return fail(gradientUnknown)
          var gradientColors = part.borderGradient.colors
          if (!Array.isArray(gradientColors) || gradientColors.length < 2 || gradientColors.length > 4)
            return fail("parts.panel.borderGradient.colors debe tener entre 2 y 4 colores")
          for (var gci = 0; gci < gradientColors.length; gci++) {
            if (!validColor(gradientColors[gci]))
              return fail("parts.panel.borderGradient.colors[" + gci + "] no es un color")
          }
          if (part.borderGradient.speed !== undefined) {
            if (!inRange(part.borderGradient.speed, 0, 60000))
              return fail("parts.panel.borderGradient.speed fuera de rango")
            if (Math.floor(Number(part.borderGradient.speed)) !== Number(part.borderGradient.speed))
              return fail("parts.panel.borderGradient.speed debe ser entero")
          }
          if (part.borderGradient.glow !== undefined
            && !inRange(part.borderGradient.glow, 0, 1))
            return fail("parts.panel.borderGradient.glow fuera de rango")
        }
      }
      if (part.border !== undefined) {
        if (!isObject(part.border)) return fail("parts." + partName + ".border debe ser un objeto")
        var borderUnknown = rejectUnknown(part.border, BORDER_KEYS, "parts." + partName + ".border")
        if (borderUnknown) return fail(borderUnknown)
        if (!validColor(part.border.color)) return fail("parts." + partName + ".border.color no es un color")
        if (part.border.width !== undefined && !inRange(part.border.width, 0, 8))
          return fail("parts." + partName + ".border.width fuera de rango")
        if (part.border.inset !== undefined && !inRange(part.border.inset, 0, 16))
          return fail("parts." + partName + ".border.inset fuera de rango")
        if (part.border.style !== undefined && BORDER_STYLES.indexOf(part.border.style) === -1)
          return fail("parts." + partName + ".border.style inválido")
        if (part.border.glow !== undefined) {
          if (partName !== "panel") return fail("parts." + partName + ".border.glow solo se permite en panel")
          if (!isObject(part.border.glow)) return fail("parts." + partName + ".border.glow debe ser un objeto")
          var glowUnknown = rejectUnknown(part.border.glow, GLOW_KEYS, "parts." + partName + ".border.glow")
          if (glowUnknown) return fail(glowUnknown)
          if (!validColor(part.border.glow.color))
            return fail("parts." + partName + ".border.glow.color no es un color")
          if (part.border.glow.radius !== undefined && !inRange(part.border.glow.radius, 0, 32))
            return fail("parts." + partName + ".border.glow.radius fuera de rango")
          if (part.border.glow.opacity !== undefined && !inRange(part.border.glow.opacity, 0, 1))
            return fail("parts." + partName + ".border.glow.opacity fuera de rango")
        }
      }
    }
  }

  if (spec.animations !== undefined) {
    if (!isObject(spec.animations)) return fail("animations debe ser un objeto")
    var animUnknown = rejectUnknown(spec.animations, ANIMATION_KEYS, "animations")
    if (animUnknown) return fail(animUnknown)
    if (spec.animations.entrance !== undefined && ENTRANCE.indexOf(spec.animations.entrance) === -1)
      return fail("animations.entrance inválido")
    if (spec.animations.exit !== undefined && ENTRANCE.indexOf(spec.animations.exit) === -1)
      return fail("animations.exit inválido")
    if (spec.animations.duration !== undefined && !inRange(spec.animations.duration, 0, 1000))
      return fail("animations.duration fuera de rango")
    if (spec.animations.selection !== undefined && !inRange(spec.animations.selection, 0, 600))
      return fail("animations.selection fuera de rango")
    if (spec.animations.stagger !== undefined && !inRange(spec.animations.stagger, 0, 200))
      return fail("animations.stagger fuera de rango")
    if (spec.animations.border !== undefined) {
      var borderAnim = spec.animations.border
      if (!isObject(borderAnim)) return fail("animations.border debe ser un objeto")
      var animBorderUnknown = rejectUnknown(borderAnim, ANIMATION_BORDER_KEYS, "animations.border")
      if (animBorderUnknown) return fail(animBorderUnknown)
      if (!Array.isArray(borderAnim.keyframes) || borderAnim.keyframes.length < 2 || borderAnim.keyframes.length > 16)
        return fail("animations.border.keyframes debe tener entre 2 y 16 pasos")
      for (var k = 0; k < borderAnim.keyframes.length; k++) {
        var frame = borderAnim.keyframes[k]
        if (!isObject(frame) || !inRange(frame.at, 0, 100) || !inRange(frame.opacity, 0, 1))
          return fail("animations.border.keyframes[" + k + "] inválido")
        var frameUnknown = rejectUnknown(frame, ["at", "opacity"], "animations.border.keyframes[" + k + "]")
        if (frameUnknown) return fail(frameUnknown)
      }
      if (borderAnim.loop !== undefined && LOOPS.indexOf(borderAnim.loop) === -1)
        return fail("animations.border.loop inválido")
      if (borderAnim.duration !== undefined && !inRange(borderAnim.duration, 0, 60000))
        return fail("animations.border.duration fuera de rango")
      if (borderAnim.fallback !== undefined && FALLBACKS.indexOf(borderAnim.fallback) === -1)
        return fail("animations.border.fallback inválido")
    }
    if (spec.animations.actions !== undefined) {
      if (!isObject(spec.animations.actions)) return fail("animations.actions debe ser un objeto")
      for (var event in spec.animations.actions) {
        if (reserved(event) || !FX_EVENT.test(event))
          return fail("animations.actions: nombre inválido " + event)
        var action = spec.animations.actions[event]
        if (!isObject(action)) return fail("animations.actions." + event + " debe ser un objeto")
        var actionUnknown = rejectUnknown(action, ACTION_KEYS, "animations.actions." + event)
        if (actionUnknown) return fail(actionUnknown)
        if (FX_EFFECTS.indexOf(action.effect) === -1)
          return fail("animations.actions." + event + ".effect inválido")
        if (action.duration !== undefined && !inRange(action.duration, 0, 1000))
          return fail("animations.actions." + event + ".duration fuera de rango")
        if (action.intensity !== undefined && !inRange(action.intensity, 0, 1))
          return fail("animations.actions." + event + ".intensity fuera de rango")
        if (action.color !== undefined && !validColor(action.color))
          return fail("animations.actions." + event + ".color no es un color")
      }
    }
  }

  if (spec.background !== undefined) {
    if (!isObject(spec.background)) return fail("background debe ser un objeto")
    var backgroundUnknown = rejectUnknown(spec.background, BACKGROUND_KEYS, "background")
    if (backgroundUnknown) return fail(backgroundUnknown)
    if (spec.background.image !== undefined) {
      if (typeof spec.background.image !== "string" || !BACKGROUND_IMAGE.test(spec.background.image))
        return fail("background.image debe ser assets/<archivo> raster")
    }
    if (spec.background.fit !== undefined && BACKGROUND_FITS.indexOf(spec.background.fit) === -1)
      return fail("background.fit inválido")
    if (spec.background.position !== undefined
      && BACKGROUND_POSITIONS.indexOf(spec.background.position) === -1)
      return fail("background.position inválido")
    if (spec.background.motion !== undefined
      && BACKGROUND_MOTIONS.indexOf(spec.background.motion) === -1)
      return fail("background.motion inválido")
    if (spec.background.opacity !== undefined && !inRange(spec.background.opacity, 0, 1))
      return fail("background.opacity fuera de rango")
    if (spec.background.blur !== undefined && !inRange(spec.background.blur, 0, 32))
      return fail("background.blur fuera de rango")
    if (spec.background.dim !== undefined && !inRange(spec.background.dim, 0, 1))
      return fail("background.dim fuera de rango")
    if (spec.background.tint !== undefined && !validColor(spec.background.tint))
      return fail("background.tint no es un color")
    if (spec.background.speed !== undefined) {
      if (!inRange(spec.background.speed, 4000, 120000))
        return fail("background.speed fuera de rango")
      if (Math.floor(Number(spec.background.speed)) !== Number(spec.background.speed))
        return fail("background.speed debe ser entero")
    }
    if (spec.background.animated !== undefined && typeof spec.background.animated !== "boolean")
      return fail("background.animated debe ser booleano")
    if (spec.background.effect !== undefined) {
      var effect = spec.background.effect
      if (!isObject(effect)) return fail("background.effect debe ser un objeto")
      var effectUnknown = rejectUnknown(effect, BACKGROUND_EFFECT_KEYS, "background.effect")
      if (effectUnknown) return fail(effectUnknown)
      if (BACKGROUND_EFFECTS.indexOf(effect.type) === -1)
        return fail("background.effect.type inválido")
      if (effect.color !== undefined && !validColor(effect.color))
        return fail("background.effect.color no es un color")
      if (effect.opacity !== undefined && !inRange(effect.opacity, 0, 1))
        return fail("background.effect.opacity fuera de rango")
      if (effect.speed !== undefined) {
        if (!inRange(effect.speed, 1000, 60000))
          return fail("background.effect.speed fuera de rango")
        if (Math.floor(Number(effect.speed)) !== Number(effect.speed))
          return fail("background.effect.speed debe ser entero")
      }
      if (effect.density !== undefined) {
        if (!inRange(effect.density, 4, 64))
          return fail("background.effect.density fuera de rango")
        if (Math.floor(Number(effect.density)) !== Number(effect.density))
          return fail("background.effect.density debe ser entero")
      }
    }
  }

  if (spec.transitions !== undefined) {
    if (!isObject(spec.transitions)) return fail("transitions debe ser un objeto")
    var transitionsUnknown = rejectUnknown(spec.transitions, ["surface", "row"], "transitions")
    if (transitionsUnknown) return fail(transitionsUnknown)
    if (spec.transitions.surface !== undefined && !inRange(spec.transitions.surface, 0, 1000))
      return fail("transitions.surface fuera de rango")
    if (spec.transitions.row !== undefined && !inRange(spec.transitions.row, 0, 1000))
      return fail("transitions.row fuera de rango")
  }

  if (spec.shaders !== undefined) {
    if (!isObject(spec.shaders)) return fail("shaders debe ser un objeto")
    for (var shader in spec.shaders) {
      if (reserved(shader)) return fail("shaders: clave reservada " + shader)
      var entry = spec.shaders[shader]
      if (!isObject(entry)) return fail("shaders." + shader + " debe ser un objeto")
      if (typeof entry.file !== "string" || !SHADER.test(entry.file) || entry.file.indexOf("..") !== -1)
        return fail("shaders." + shader + ".file debe ser shaders/<archivo>.frag")
      if (entry.uniforms !== undefined && !isObject(entry.uniforms))
        return fail("shaders." + shader + ".uniforms debe ser un objeto")
      if (entry.uniforms) {
        for (var uniform in entry.uniforms) {
          var uv = entry.uniforms[uniform]
          if (typeof uv !== "string" && typeof uv !== "number" && typeof uv !== "boolean")
            return fail("shaders." + shader + ".uniforms." + uniform + " inválido")
        }
      }
    }
  }

  return { ok: true, error: "" }
}

function resolveInner(spec, builtIns, Color) {
  var checked = validate(spec)
  if (!checked.ok) return checked

  var baseId = spec.extends || (own(builtIns, spec.id) ? spec.id : "glass")
  if (!own(builtIns, baseId)) return fail("extends desconocido: " + baseId)
  var base = builtIns[baseId]

  var resolvedVars = {}
  var resolving = {}

  function lookup(name) {
    if (own(resolvedVars, name)) return resolvedVars[name]
    if (spec.vars && own(spec.vars, name)) {
      if (resolving[name]) return undefined
      resolving[name] = true
      var raw = spec.vars[name]
      var value = raw
      if (typeof raw === "string") {
        var asColor = Color.resolve(raw, lookup, [])
        if (asColor) value = asColor
      }
      delete resolving[name]
      resolvedVars[name] = value
      return value
    }
    if (spec.palette && own(spec.palette, name)) return spec.palette[name]
    return undefined
  }

  for (var v in spec.vars || {}) lookup(v)

  var palette = {}
  var paletteKeys = ["canvas", "ink", "accent", "muted", "selection", "danger"]
  for (var p = 0; p < paletteKeys.length; p++) {
    var key = paletteKeys[p]
    if (spec.palette[key] === undefined) continue
    var color = Color.resolve(spec.palette[key], lookup, [])
    if (!color) return fail("palette." + key + " no se pudo resolver")
    palette[key] = color
  }

  function colorOf(value, label) {
    var resolved = Color.resolve(value, lookup, [])
    if (!resolved) throw new Error(label + " no se pudo resolver")
    return resolved
  }

  var parts = {}
  try {
    for (var pi = 0; pi < PART_NAMES.length; pi++) {
      var partName = PART_NAMES[pi]
      var source = spec.parts && spec.parts[partName]
      if (!source) continue
      var part = {}
      if (source.background !== undefined) part.background = colorOf(source.background, "parts." + partName + ".background")
      if (source.text !== undefined) part.text = colorOf(source.text, "parts." + partName + ".text")
      if (source.muted !== undefined) part.muted = colorOf(source.muted, "parts." + partName + ".muted")
      if (partName === "panel") {
        if (source.specular !== undefined) part.specular = source.specular
        if (source.bevel !== undefined) part.bevel = source.bevel
        if (source.volume !== undefined) part.volume = source.volume
        if (source.sheen !== undefined) part.sheen = source.sheen
        if (source.sweep !== undefined) part.sweep = source.sweep
        if (source.stripe !== undefined) part.stripe = colorOf(source.stripe, "parts.panel.stripe")
        if (source.borderGradient !== undefined) {
          part.borderGradient = { colors: [] }
          for (var bgi = 0; bgi < source.borderGradient.colors.length; bgi++) {
            part.borderGradient.colors.push(colorOf(
              source.borderGradient.colors[bgi],
              "parts.panel.borderGradient.colors[" + bgi + "]"))
          }
          if (source.borderGradient.speed !== undefined)
            part.borderGradient.speed = source.borderGradient.speed
          if (source.borderGradient.glow !== undefined)
            part.borderGradient.glow = source.borderGradient.glow
        }
      }
      if (source.border !== undefined) {
        part.border = { color: colorOf(source.border.color, "parts." + partName + ".border.color") }
        if (source.border.width !== undefined) part.border.width = source.border.width
        if (source.border.inset !== undefined) part.border.inset = source.border.inset
        if (source.border.style !== undefined) part.border.style = source.border.style
        if (source.border.glow !== undefined) {
          part.border.glow = {
            color: colorOf(source.border.glow.color, "parts." + partName + ".border.glow.color")
          }
          if (source.border.glow.radius !== undefined) part.border.glow.radius = source.border.glow.radius
          if (source.border.glow.opacity !== undefined) part.border.glow.opacity = source.border.glow.opacity
        }
      }
      parts[partName] = part
    }
  } catch (error) {
    return fail(String(error.message || error))
  }

  var panel = parts.panel || {}
  var list = parts.list || {}
  var field = parts.field || {}
  var row = parts.row || {}
  var selected = parts["row.selected"] || {}
  var preview = parts.preview || {}
  var settings = parts.settings || {}
  var geometry = spec.geometry || {}
  var animations = spec.animations || {}
  var transitions = spec.transitions || {}
  var panelBg = panel.background || palette.canvas
  var panelBorder = panel.border || { color: palette.ink, width: base.borderWidth, style: base.borderStyle }
  var borderGradient = panel.borderGradient || null
  var rowBg = row.background || ""
  var rowBorder = row.border || {}
  var selectedBg = selected.background || ""
  var selectedBorder = selected.border || {}

  var theme = {}
  for (var baseKey in base) theme[baseKey] = base[baseKey]
  theme.id = spec.id
  theme.name = typeof spec.name === "string" && spec.name.length > 0 ? spec.name : spec.id

  theme.canvasTint = Color.withoutAlpha(panelBg)
  theme.canvasMix = 1
  theme.surfaceTint = 0
  theme.surfaceDarken = 0
  theme.surfaceAlpha = Color.alpha(panelBg) || base.surfaceAlpha
  theme.opaqueAlpha = Math.min(1, Math.max(theme.surfaceAlpha, 0.96))
  theme.inkTint = palette.ink
  theme.inkMix = 1
  theme.accentTint = palette.accent
  theme.fieldAlpha = base.fieldAlpha
  theme.fieldBorderAlpha = base.fieldBorderAlpha
  theme.rowAlpha = base.rowAlpha
  theme.rowBorderAlpha = rowBorder.color ? Color.alpha(rowBorder.color) : base.rowBorderAlpha
  theme.borderAlpha = panelBorder.color ? Color.alpha(panelBorder.color) : base.borderAlpha
  theme.borderStyle = panelBorder.style || base.borderStyle
  theme.borderWidth = panelBorder.width !== undefined ? panelBorder.width : base.borderWidth
  theme.borderInset = panelBorder.inset !== undefined ? panelBorder.inset : 0
  theme.rowRadius = geometry.rowRadius !== undefined ? geometry.rowRadius : base.rowRadius
  theme.rowJoin = geometry.rowJoin || "separate"
  theme.rowGap = geometry.rowGap !== undefined ? geometry.rowGap : 2
  theme.radius = geometry.radius !== undefined ? geometry.radius : base.radius
  theme.spacing = geometry.spacing
  theme.inset = geometry.inset
  theme.rowText = selected.text && Color.equals(selected.text, palette.accent) ? "accent" : "foreground"
  theme.rimTint = panelBorder.glow && panelBorder.glow.color
    ? panelBorder.glow.color : (panelBorder.color || base.rimTint)
  theme.rimAlpha = panelBorder.glow && panelBorder.glow.opacity !== undefined
    ? panelBorder.glow.opacity : 0.10
  theme.specularAlpha = panel.specular !== undefined ? panel.specular : base.specularAlpha
  theme.innerBevelAlpha = panel.bevel !== undefined ? panel.bevel : base.innerBevelAlpha
  theme.volumeAlpha = panel.volume !== undefined ? panel.volume : base.volumeAlpha
  theme.sheen = panel.sheen !== undefined ? panel.sheen : base.sheen
  theme.sweepGain = panel.sweep !== undefined ? panel.sweep : 0.07
  theme.stripeTint = panel.stripe || base.stripeTint
  theme.borderGradientColors = borderGradient ? borderGradient.colors : []
  theme.borderGradientSpeed = borderGradient
    ? (borderGradient.speed !== undefined ? borderGradient.speed : 6000) : 0
  theme.borderGradientGlow = borderGradient
    ? (borderGradient.glow !== undefined ? borderGradient.glow : 0.6) : 0

  if (animations.entrance) theme.entranceStyle = animations.entrance
  if (animations.exit) theme.exitStyle = animations.exit
  if (animations.duration !== undefined) theme.entranceMs = animations.duration
  if (animations.selection !== undefined) theme.selectionMs = animations.selection
  if (animations.stagger !== undefined) theme.rowStaggerMs = animations.stagger
  if (animations.border) {
    theme.glowMs = animations.border.duration !== undefined ? animations.border.duration : 4200
    theme.borderLoop = animations.border.loop || "pulse"
    theme.glow = theme.borderLoop === "pulse" || theme.borderLoop === "infinite"
    theme.borderKeyframes = animations.border.keyframes
    theme.borderFallback = animations.border.fallback || "none"
  }
  theme.background = null
  if (spec.background) {
    var bg = spec.background
    theme.background = {
      image: bg.image !== undefined ? bg.image : "",
      fit: bg.fit || "cover",
      position: bg.position || "center",
      opacity: bg.opacity !== undefined ? bg.opacity : 1,
      blur: bg.blur !== undefined ? bg.blur : 0,
      dim: bg.dim !== undefined ? bg.dim : 0,
      tint: bg.tint ? colorOf(bg.tint, "background.tint") : "",
      motion: bg.motion || "none",
      speed: bg.speed !== undefined ? bg.speed : 18000,
      animated: bg.animated === true,
      effect: null
    }
    if (bg.effect) {
      theme.background.effect = {
        type: bg.effect.type,
        color: bg.effect.color ? colorOf(bg.effect.color, "background.effect.color") : "",
        opacity: bg.effect.opacity !== undefined ? bg.effect.opacity : 0.18,
        speed: bg.effect.speed !== undefined ? bg.effect.speed : 9000,
        density: bg.effect.density !== undefined ? bg.effect.density : 26
      }
    }
  }

  theme.actions = {}
  if (animations.actions) {
    for (var actionName in animations.actions) {
      var actionSpec = animations.actions[actionName]
      theme.actions[actionName] = {
        effect: actionSpec.effect,
        duration: actionSpec.duration !== undefined ? actionSpec.duration : 160,
        intensity: actionSpec.intensity !== undefined ? actionSpec.intensity : 0.15,
        color: actionSpec.color
          ? colorOf(actionSpec.color, "animations.actions." + actionName + ".color") : ""
      }
    }
  }
  if (transitions.surface !== undefined) theme.exitMs = transitions.surface
  else if (animations.duration !== undefined) theme.exitMs = animations.duration
  if (transitions.row !== undefined && animations.selection === undefined) theme.selectionMs = transitions.row
  if (transitions.row !== undefined) theme.transitionRow = transitions.row

  theme.typography = { family: "sans", size: 15, rowSize: 14, lineHeight: 1.25 }
  if (spec.typography) {
    for (var ti = 0; ti < TYPOGRAPHY_KEYS.length; ti++) {
      var typeKey = TYPOGRAPHY_KEYS[ti]
      if (!own(spec.typography, typeKey)) continue
      if (typeKey === "effectColor")
        theme.typography[typeKey] = colorOf(spec.typography[typeKey], "typography.effectColor")
      else
        theme.typography[typeKey] = spec.typography[typeKey]
    }
  }

  theme.panelColor = panelBg
  theme.panelBorder = panelBorder.color || ""
  theme.rowBackground = rowBg
  theme.rowBorder = rowBorder.color || ""
  theme.rowMuted = row.muted || ""
  theme.selectedMuted = selected.muted || ""
  theme.selectedBackground = selectedBg
  theme.selectedBorder = selectedBorder.color || ""
  theme.selectedText = selected.text || ""
  theme.previewBackground = preview.background || ""
  theme.previewBorder = preview.border ? preview.border.color : ""
  theme.previewBorderWidth = preview.border && preview.border.width !== undefined ? preview.border.width : 1
  theme.previewMuted = preview.muted || ""
  theme.settingsBackground = settings.background || ""
  theme.settingsBorder = settings.border ? settings.border.color : ""
  theme.settingsBorderWidth = settings.border && settings.border.width !== undefined ? settings.border.width : 1
  theme.settingsMuted = settings.muted || ""
  theme.listBackground = list.background || ""
  theme.listBorder = list.border ? list.border.color : ""
  theme.listBorderWidth = list.border && list.border.width !== undefined ? list.border.width : 1
  theme.listMuted = list.muted || ""
  theme.listRadius = geometry.listRadius !== undefined ? geometry.listRadius : undefined
  theme.listPadding = geometry.listPadding !== undefined ? geometry.listPadding : 0
  theme.previewPadding = geometry.previewPadding !== undefined ? geometry.previewPadding : 12
  theme.rowBorderWidth = row.border && row.border.width !== undefined ? row.border.width : 1
  theme.selectedBorderWidth = selected.border && selected.border.width !== undefined ? selected.border.width : 1
  theme.fieldBackground = field.background || ""
  theme.fieldBorder = field.border ? field.border.color : ""
  theme.fieldBorderWidth = field.border && field.border.width !== undefined ? field.border.width : 1
  theme.fieldText = field.text || ""
  theme.fieldMuted = field.muted || ""
  theme.fieldRadius = geometry.fieldRadius !== undefined ? geometry.fieldRadius : undefined
  theme.fieldHeight = geometry.fieldHeight !== undefined ? geometry.fieldHeight : undefined
  theme.parts = parts
  theme.palette = palette
  theme.animations = animations
  theme.transitions = transitions
  theme.shaders = spec.shaders || {}
  theme.vars = resolvedVars

  return { ok: true, theme: theme }
}

function resolve(spec, builtIns, Color) {
  try {
    return resolveInner(spec, builtIns, Color)
  } catch (error) {
    return fail("no se pudo resolver: " + String(error && error.message ? error.message : error))
  }
}

if (typeof module !== "undefined" && module.exports) {
  module.exports = {
    API_VERSION: API_VERSION,
    validate: validate,
    resolve: resolve,
    PART_NAMES: PART_NAMES,
    ENTRANCE: ENTRANCE,
    BORDER_STYLES: BORDER_STYLES,
    LOOPS: LOOPS,
    FALLBACKS: FALLBACKS,
    FX_EFFECTS: FX_EFFECTS
  }
}
