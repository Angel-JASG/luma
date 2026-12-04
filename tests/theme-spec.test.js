#!/usr/bin/env node
// node tests/theme-spec.test.js

const fs = require("fs")
const path = require("path")
const { loadLibrary, test, eq, summary } = require("./harness")

const ThemeSpec = loadLibrary("core/ThemeSpec.js")
const Themes = loadLibrary("core/Themes.js")
const Color = loadLibrary("core/Color.js")
const Jsonc = loadLibrary("core/Jsonc.js")

function example(id) {
  const file = path.join(__dirname, "..", "themes", id, "theme.jsonc")
  return Jsonc.parse(fs.readFileSync(file, "utf8")).value
}

function resolve(id) {
  return ThemeSpec.resolve(example(id), Themes.THEMES, Color)
}

test("resuelve los tres ejemplos", () => {
  for (const id of ["nocturne", "neon", "paper"]) {
    const result = resolve(id)
    eq(result.ok, true, id)
    eq(result.theme.id, id)
  }
})

test("nocturne mapea paleta, geometría y filas", () => {
  const t = resolve("nocturne").theme
  eq(t.canvasTint, "#1c1a16")
  eq(t.inkTint, "#eae6de")
  eq(t.accentTint, "#8ea9c1")
  eq(t.radius, 12)
  eq(t.rowRadius, 0)
  eq(t.rowText, "foreground")
  eq(t.selectedBackground, "#2e8ea9c1")
  eq(t.glow, false)
})

test("neon activa borde animado y shader", () => {
  const t = resolve("neon").theme
  eq(t.glow, true)
  eq(t.glowMs, 2600)
  eq(t.borderStyle, "double")
  eq(t.borderKeyframes.length, 3)
  eq(t.shaders.border.file, "shaders/border.frag")
  eq(t.selectedText, "#ffffff")
})

test("paper es claro y conserva su tinta", () => {
  const t = resolve("paper").theme
  eq(t.canvasTint, "#fbf6ea")
  eq(t.inkTint, "#2b2219")
  eq(t.accentTint, "#7b4a66")
  eq(t.surfaceAlpha > 0.9, true)
  eq(t.opaqueAlpha > 0.97, true)
})

test("previewPadding se resuelve con defecto y rango", () => {
  const without = example("nocturne")
  delete without.geometry.previewPadding
  eq(ThemeSpec.resolve(without, Themes.THEMES, Color).theme.previewPadding, 12)

  const custom = example("paper")
  custom.geometry.previewPadding = 8
  eq(ThemeSpec.resolve(custom, Themes.THEMES, Color).theme.previewPadding, 8)

  const bad = example("paper")
  bad.geometry.previewPadding = 33
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)
})

test("pixel-art es duro, monocromo y sin gradiente", () => {
  const t = resolve("pixel-art").theme
  eq(t.radius, 0)
  eq(t.rowRadius, 0)
  eq(t.borderStyle, "double")
  eq(t.borderGradientColors, [])
  eq(t.previewPadding, 12)
  eq(t.entranceStyle, "pop")
  eq(t.exitStyle, "shrink")
  eq(t.typography.family, "pixel")
})

test("la fuente pixel viaja con el plugin", () => {
  eq(fs.existsSync(path.join(__dirname, "..", "assets", "fonts", "Silkscreen-Regular.ttf")), true)
})

test("borderWidth acepta el borde grueso de los temas con degradado", () => {
  const thick = example("aurora-edge")
  eq(thick.geometry.borderWidth, 5)
  eq(ThemeSpec.resolve(thick, Themes.THEMES, Color).theme.borderWidth, 5)

  const tooMuch = example("aurora-edge")
  tooMuch.geometry.borderWidth = 9
  eq(ThemeSpec.resolve(tooMuch, Themes.THEMES, Color).ok, false)
})

test("extends usa el tema base y rechaza desconocidos", () => {
  const spec = example("nocturne")
  spec.extends = "vercel"
  const result = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(result.ok, true)

  spec.extends = "no-existe"
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)
})

test("rechaza colores irresolubles y vars cíclicas", () => {
  const bad = example("nocturne")
  bad.palette.accent = "var(no-existe)"
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)

  const cycle = example("nocturne")
  cycle.vars.a = "var(b)"
  cycle.vars.b = "var(a)"
  cycle.palette.accent = "var(a)"
  eq(ThemeSpec.resolve(cycle, Themes.THEMES, Color).ok, false)
})

test("rechaza tipografía con claves reservadas", () => {
  const bad = example("nocturne")
  bad.typography = JSON.parse('{"__proto__": {"size": 999999}}')
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)
})

test("una expresión de color muy profunda no lanza", () => {
  const deep = "lighten(".repeat(200) + "#ffffff" + ")".repeat(200)
  const bad = example("nocturne")
  bad.palette.canvas = deep
  const result = ThemeSpec.resolve(bad, Themes.THEMES, Color)
  eq(result.ok, false)
})

test("rechaza claves reservadas en vars", () => {
  const bad = example("nocturne")
  bad.vars = JSON.parse('{"__proto__": "#fff"}')
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)
})

test("resuelve effectColor y valores por defecto del borde", () => {
  const spec = example("nocturne")
  spec.typography.effect = "outline"
  spec.typography.effectColor = "var(accent)"
  spec.animations = { border: { keyframes: [{ at: 0, opacity: 0.2 }, { at: 100, opacity: 0.8 }] } }
  const result = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(result.ok, true)
  eq(result.theme.typography.effect, "outline")
  eq(result.theme.typography.effectColor, result.theme.accentTint)
  eq(result.theme.borderLoop, "pulse")
  eq(result.theme.glowMs, 4200)
  eq(result.theme.borderKeyframes.length, 2)
})

test("resuelve parts.list y los anchos de borde", () => {
  const spec = example("paper")
  spec.geometry.listRadius = 14
  spec.geometry.listPadding = 6
  spec.parts.list = {
    background: "#101010",
    border: { color: "#ffffff", width: 2 },
    muted: "#999999"
  }
  spec.parts.row = { border: { color: "#ffffff", width: 2 } }
  spec.parts["row.selected"] = { border: { color: "#ffffff", width: 3 } }
  spec.parts.preview = { border: { color: "#ffffff", width: 2 } }
  spec.parts.settings = { border: { color: "#ffffff", width: 2 } }
  const result = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(result.ok, true)
  const t = result.theme
  eq(t.listRadius, 14)
  eq(t.listPadding, 6)
  eq(t.listBorderWidth, 2)
  eq(t.listBackground.length > 0, true)
  eq(t.listMuted, "#999999")
  eq(t.rowBorderWidth, 2)
  eq(t.selectedBorderWidth, 3)
  eq(t.previewBorderWidth, 2)
  eq(t.settingsBorderWidth, 2)
})

test("resuelve rowJoin y rowGap", () => {
  const base = example("aurora")
  delete base.geometry.rowJoin
  delete base.geometry.rowGap
  delete base.parts.list
  const t = ThemeSpec.resolve(base, Themes.THEMES, Color).theme
  eq(t.rowJoin, "separate")
  eq(t.rowGap, 2)
  const spec = example("paper")
  spec.geometry.rowJoin = "joined"
  spec.geometry.rowGap = 0
  const joined = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(joined.ok, true)
  eq(joined.theme.rowJoin, "joined")
  eq(joined.theme.rowGap, 0)
  spec.geometry.rowJoin = "otro"
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)
})

test("la geometría rechaza decimales", () => {
  const spec = example("paper")
  spec.geometry.listPadding = 6.5
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)
})

test("parts.list no acepta text", () => {
  const spec = example("paper")
  spec.parts.list = { text: "#ffffff" }
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)
})

test("parts.list es opcional y no altera el layout por defecto", () => {
  const spec = example("aurora")
  delete spec.geometry.rowJoin
  delete spec.geometry.rowGap
  delete spec.parts.list
  const t = ThemeSpec.resolve(spec, Themes.THEMES, Color).theme
  eq(t.listBackground, "")
  eq(t.listPadding, 0)
  eq(t.listRadius, undefined)
})

test("aurora-edge resuelve el borde degradado", () => {
  const t = resolve("aurora-edge").theme
  eq(t.borderGradientColors.length, 4)
  eq(t.borderGradientColors[0], "#2ee6ff")
  eq(t.borderGradientSpeed, 6000)
  eq(t.borderGradientGlow, 0.16)
  eq(t.borderStyle, "hairline")
  eq(t.borderWidth, 5)
  eq(t.radius, 20)
})

test("aurum resuelve el oro fundido", () => {
  const t = resolve("aurum").theme
  eq(t.borderGradientColors.length, 4)
  eq(t.borderGradientSpeed, 8000)
  eq(t.borderGradientGlow, 0.16)
  eq(t.borderStyle, "hairline")
})

test("borderGradient valida colores y rangos", () => {
  const few = example("aurora-edge")
  few.parts.panel.borderGradient.colors = ["#ffffff"]
  eq(ThemeSpec.resolve(few, Themes.THEMES, Color).ok, false)

  const many = example("aurora-edge")
  many.parts.panel.borderGradient.colors = ["#ffffff", "#000000", "#111111", "#222222", "#333333"]
  eq(ThemeSpec.resolve(many, Themes.THEMES, Color).ok, false)

  const badColor = example("aurora-edge")
  badColor.parts.panel.borderGradient.colors[1] = "var(no-existe)"
  eq(ThemeSpec.resolve(badColor, Themes.THEMES, Color).ok, false)

  const badSpeed = example("aurora-edge")
  badSpeed.parts.panel.borderGradient.speed = 60001
  eq(ThemeSpec.resolve(badSpeed, Themes.THEMES, Color).ok, false)

  const decimalSpeed = example("aurora-edge")
  decimalSpeed.parts.panel.borderGradient.speed = 10.5
  eq(ThemeSpec.resolve(decimalSpeed, Themes.THEMES, Color).ok, false)

  const badGlow = example("aurora-edge")
  badGlow.parts.panel.borderGradient.glow = 1.1
  eq(ThemeSpec.resolve(badGlow, Themes.THEMES, Color).ok, false)
})

test("borderGradient es opcional y no altera temas sin él", () => {
  const t = resolve("nocturne").theme
  eq(t.borderGradientColors, [])
  eq(t.borderGradientSpeed, 0)
  eq(t.borderGradientGlow, 0)
})

test("resuelve los efectos de panel", () => {
  const spec = example("paper")
  spec.parts.panel.specular = 0.3
  spec.parts.panel.bevel = 0.45
  spec.parts.panel.volume = 0.35
  spec.parts.panel.sheen = false
  spec.parts.panel.sweep = 0.12
  spec.parts.panel.stripe = "#ffffff"
  const t = ThemeSpec.resolve(spec, Themes.THEMES, Color).theme
  eq(t.specularAlpha, 0.3)
  eq(t.innerBevelAlpha, 0.45)
  eq(t.volumeAlpha, 0.35)
  eq(t.sheen, false)
  eq(t.sweepGain, 0.12)
  eq(t.stripeTint, "#ffffff")
  eq(t.rimAlpha, 0.10)
})

test("resuelve acciones animadas con color", () => {
  const spec = example("aurora-edge")
  const t = ThemeSpec.resolve(spec, Themes.THEMES, Color).theme
  eq(t.actions.type.effect, "pulse")
  eq(t.actions.type.duration, 90)
  eq(t.actions.type.color, "#2ee6ff")
  eq(t.actions.resolve.effect, "glow")
})

test("pixel-art define acciones para todos los eventos", () => {
  const t = resolve("pixel-art").theme
  for (const event of ["open", "type", "select", "resolve", "execute", "copy", "error", "close"])
    eq(typeof t.actions[event].effect, "string", event)
  eq(t.actions.type.effect, "glow")
  eq(t.actions.select.effect, "pulse")
  eq(t.actions.error.effect, "shake")
  eq(t.actions.copy.effect, "flash")
})

test("un tema sin acciones deja el mapa vacío", () => {
  const t = resolve("nocturne").theme
  eq(t.actions, {})
})

test("rechaza acciones fuera de contrato", () => {
  const spec = example("nocturne")
  spec.animations = { actions: { type: { effect: "zoom" } } }
  eq(ThemeSpec.resolve(spec, Themes.THEMES, Color).ok, false)

  const slow = example("nocturne")
  slow.animations = { actions: { type: { effect: "pulse", duration: 1001 } } }
  eq(ThemeSpec.resolve(slow, Themes.THEMES, Color).ok, false)

  const loud = example("nocturne")
  loud.animations = { actions: { "Bad Name": { effect: "pulse" } } }
  eq(ThemeSpec.resolve(loud, Themes.THEMES, Color).ok, false)
})

test("resuelve el fondo matrix de hacker", () => {
  const t = resolve("hacker").theme
  eq(t.background.effect.type, "matrix")
  eq(t.background.effect.color, "#39ff4a")
  eq(t.background.dim, 0.14)
  eq(t.background.motion, "none")
})

test("acepta fondos con imagen y rechaza rutas fuera de assets", () => {
  const spec = example("paper")
  spec.background = {
    image: "assets/bg.webp",
    fit: "cover",
    position: "top",
    opacity: 0.8,
    blur: 12,
    dim: 0.2,
    tint: "#000000",
    motion: "kenburns",
    speed: 18000,
    animated: true
  }
  const result = ThemeSpec.resolve(spec, Themes.THEMES, Color)
  eq(result.ok, true)
  eq(result.theme.background.fit, "cover")
  eq(result.theme.background.tint, "#000000")

  const bad = example("paper")
  bad.background = { image: "assets/../secret.png" }
  eq(ThemeSpec.resolve(bad, Themes.THEMES, Color).ok, false)

  const effect = example("paper")
  effect.background = { effect: { type: "rain" } }
  eq(ThemeSpec.resolve(effect, Themes.THEMES, Color).ok, false)
})

test("un tema sin fondo resuelve null", () => {
  eq(resolve("nocturne").theme.background, null)
})

test("una spec inválida no lanza", () => {
  eq(ThemeSpec.resolve(null, Themes.THEMES, Color).ok, false)
  eq(ThemeSpec.resolve({ apiVersion: 1, id: "x" }, Themes.THEMES, Color).ok, false)
})

summary("theme-spec.test.js")
