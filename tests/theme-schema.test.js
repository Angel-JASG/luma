#!/usr/bin/env node
// node tests/theme-schema.test.js

const fs = require("fs")
const path = require("path")
const { loadLibrary, test, eq, summary } = require("./harness")

const Schema = loadLibrary("core/Schema.js")
const Jsonc = loadLibrary("core/Jsonc.js")
const schema = JSON.parse(fs.readFileSync(path.join(__dirname, "..", "theme.schema.json"), "utf8"))

function example(id) {
  const file = path.join(__dirname, "..", "themes", id, "theme.jsonc")
  return Jsonc.parse(fs.readFileSync(file, "utf8")).value
}

test("los ejemplos cumplen el esquema", () => {
  for (const id of ["nocturne", "neon", "paper", "pixel-art"]) {
    const result = Schema.validate(example(id), schema)
    eq(result.ok, true, id)
  }
})

test("rechaza apiVersion, id y colores inválidos", () => {
  const base = example("nocturne")
  const noVersion = JSON.parse(JSON.stringify(base))
  delete noVersion.apiVersion
  eq(Schema.validate(noVersion, schema).ok, false)

  const badId = JSON.parse(JSON.stringify(base))
  badId.id = "Nocturne"
  eq(Schema.validate(badId, schema).ok, false)

  const badColor = JSON.parse(JSON.stringify(base))
  badColor.palette.accent = "morado"
  eq(Schema.validate(badColor, schema).ok, false)
})

test("rechaza propiedades y estilos desconocidos", () => {
  const extra = JSON.parse(JSON.stringify(example("nocturne")))
  extra.todo = true
  eq(Schema.validate(extra, schema).ok, false)

  const style = JSON.parse(JSON.stringify(example("neon")))
  style.parts.panel.border.style = "triple"
  eq(Schema.validate(style, schema).ok, false)
})

test("rechaza shaders fuera de la carpeta del tema", () => {
  const bad = JSON.parse(JSON.stringify(example("neon")))
  bad.shaders.border.file = "../fuera.frag"
  eq(Schema.validate(bad, schema).ok, false)

  const absolute = JSON.parse(JSON.stringify(example("neon")))
  absolute.shaders.border.file = "/tmp/fuera.frag"
  eq(Schema.validate(absolute, schema).ok, false)

  const traversal = JSON.parse(JSON.stringify(example("neon")))
  traversal.shaders.border.file = "shaders/../../x.frag"
  eq(Schema.validate(traversal, schema).ok, false)
})

test("acepta hex de 8 dígitos como ARGB", () => {
  const ok = JSON.parse(JSON.stringify(example("paper")))
  ok.palette.canvas = "#fffdf8ff"
  eq(Schema.validate(ok, schema).ok, true)
})

test("rechaza animaciones fuera de rango", () => {
  const bad = JSON.parse(JSON.stringify(example("neon")))
  bad.animations.border.duration = 999999
  eq(Schema.validate(bad, schema).ok, false)
  bad.animations.border.duration = 4200
  bad.animations.border.keyframes = [{ at: 0, opacity: 0.5 }]
  eq(Schema.validate(bad, schema).ok, false)
})

test("acepta parts.list y su geometría", () => {
  const spec = JSON.parse(JSON.stringify(example("paper")))
  spec.geometry.listRadius = 14
  spec.geometry.listPadding = 6
  spec.parts.list = {
    background: "rgba(var(fg), 0.06)",
    border: { color: "rgba(var(fg), 0.20)", width: 2 },
    muted: "var(muted)"
  }
  eq(Schema.validate(spec, schema).ok, true, "list válido")

  spec.geometry.listPadding = 40
  eq(Schema.validate(spec, schema).ok, false, "padding fuera de rango")

  spec.geometry.listPadding = 6
  spec.parts.list.text = "#ffffff"
  eq(Schema.validate(spec, schema).ok, false, "list sin text")

  delete spec.parts.list.text
  spec.geometry.rowJoin = "joined"
  spec.geometry.rowGap = 0
  eq(Schema.validate(spec, schema).ok, true, "rowJoin joined")

  spec.geometry.rowJoin = "otro"
  eq(Schema.validate(spec, schema).ok, false, "rowJoin inválido")
})

test("acepta los efectos de panel y rechaza el resto de parts", () => {
  const spec = JSON.parse(JSON.stringify(example("paper")))
  spec.parts.panel.specular = 0.3
  spec.parts.panel.bevel = 0.45
  spec.parts.panel.volume = 0.35
  spec.parts.panel.sheen = true
  spec.parts.panel.sweep = 0.12
  spec.parts.panel.stripe = "#ffffff"
  eq(Schema.validate(spec, schema).ok, true, "panel extras")

  spec.parts.panel.specular = 2
  eq(Schema.validate(spec, schema).ok, false, "specular fuera de rango")

  const row = JSON.parse(JSON.stringify(example("paper")))
  row.parts.row.specular = 0.3
  eq(Schema.validate(row, schema).ok, false, "specular en row")
})

test("acepta acciones animadas y valida sus rangos", () => {
  const spec = JSON.parse(JSON.stringify(example("paper")))
  spec.animations.actions = {
    type: { effect: "pulse", duration: 90, intensity: 0.12, color: "#ffffff" }
  }
  eq(Schema.validate(spec, schema).ok, true, "acción válida")

  spec.animations.actions.type.effect = "zoom"
  eq(Schema.validate(spec, schema).ok, false, "efecto inválido")

  spec.animations.actions.type.effect = "pulse"
  spec.animations.actions.type.duration = 1001
  eq(Schema.validate(spec, schema).ok, false, "duración fuera de rango")
})

test("acepta fondos y rechaza rutas o efectos inválidos", () => {
  const spec = JSON.parse(JSON.stringify(example("paper")))
  spec.background = {
    image: "assets/bg.webp",
    fit: "cover",
    motion: "kenburns",
    effect: { type: "matrix", color: "#ffffff", density: 26 }
  }
  eq(Schema.validate(spec, schema).ok, true, "fondo válido")

  spec.background.image = "../bg.png"
  eq(Schema.validate(spec, schema).ok, false, "ruta fuera de assets")

  spec.background.image = "assets/bg.webp"
  spec.background.effect.type = "rain"
  eq(Schema.validate(spec, schema).ok, false, "efecto inválido")
})

summary("theme-schema.test.js")
