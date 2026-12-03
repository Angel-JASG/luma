#!/usr/bin/env node
// node tests/appearance.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Appearance = loadLibrary("core/Appearance.js")

function helpers(overrides) {
  const base = {
    resolve: function(id) {
      return {
        id: id,
        name: id.toUpperCase(),
        canvasTint: "",
        canvasMix: 0,
        surfaceTint: 0.5,
        inkTint: "",
        accentTint: "",
        radius: 12,
        surfaceAlpha: 1,
        borderAlpha: 0.3,
        rowAlpha: 0.1
      }
    },
    isOwnCanvas: function() { return false },
    text: function(value) { return typeof value === "string" ? value : "" },
    mix: function(a, b, t) { return a + "|" + b + "|" + t },
    tint: function(value) { return "tint:" + value },
    background: "bg",
    foreground: "fg",
    accent: "accent"
  }
  Object.assign(base, overrides || {})
  return base
}

test("una tarjeta por id con sus tokens", () => {
  const cards = Appearance.cards(["glass", "neon"], { theme: "neon", themes: {} }, helpers())
  eq(cards.length, 2)
  eq(cards[0].id, "glass")
  eq(cards[0].name, "GLASS")
  eq(cards[0].current, false)
  eq(cards[1].current, true)
  eq(cards[0].radius, 12)
  eq(cards[0].surfaceAlpha, 1)
})

test("paint usa el canvas propio o el surface", () => {
  const own = helpers({
    isOwnCanvas: function(theme) { return theme.id === "own" },
    resolve: function(id) {
      return id === "own"
        ? { id: id, name: id, canvasTint: "ct", canvasMix: 0.2, surfaceTint: 0.5, inkTint: "", accentTint: "", radius: 1, surfaceAlpha: 1, borderAlpha: 0, rowAlpha: 0 }
        : { id: id, name: id, canvasTint: "", surfaceTint: 0.5, inkTint: "", accentTint: "", radius: 1, surfaceAlpha: 1, borderAlpha: 0, rowAlpha: 0 }
    }
  })
  const cards = Appearance.cards(["own", "plain"], { theme: "own", themes: {} }, own)
  eq(cards[0].paint, "bg|tint:ct|0.2")
  eq(cards[1].paint, "bg|fg|0.5")
})

test("ink y tone caen al color base si el token no es texto", () => {
  const cards = Appearance.cards(["x"], { theme: "x", themes: {} }, helpers())
  eq(cards[0].ink, "fg")
  eq(cards[0].tone, "accent")
})

test("ink y tone usan el token cuando es texto", () => {
  const custom = helpers({
    resolve: function(id) {
      return { id: id, name: id, canvasTint: "", surfaceTint: 0.5, inkTint: "it", accentTint: "at", radius: 1, surfaceAlpha: 1, borderAlpha: 0, rowAlpha: 0 }
    }
  })
  const cards = Appearance.cards(["x"], { theme: "x", themes: {} }, custom)
  eq(cards[0].ink, "tint:it")
  eq(cards[0].tone, "tint:at")
})

test("pasa config.themes al resolver", () => {
  let received = null
  const custom = helpers({
    resolve: function(id, themes) {
      received = themes
      return { id: id, name: id, canvasTint: "", surfaceTint: 0.5, inkTint: "", accentTint: "", radius: 1, surfaceAlpha: 1, borderAlpha: 0, rowAlpha: 0 }
    }
  })
  const themes = { "preset-1": { base: "glass" } }
  Appearance.cards(["preset-1"], { theme: "glass", themes: themes }, custom)
  eq(received, themes)
})

test("un tema de usuario en specs gana al resolver", () => {
  const specs = {
    paper: {
      id: "paper", name: "Paper", canvasTint: "", surfaceTint: 0.5,
      inkTint: "", accentTint: "", radius: 12, surfaceAlpha: 1, borderAlpha: 0.2, rowAlpha: 0.1
    }
  }
  const cards = Appearance.cards(["paper"], { theme: "paper", themes: {} }, helpers(), specs)
  eq(cards[0].name, "Paper")
  eq(cards[0].current, true)
})

test("una tarjeta de un preset se puede borrar y una de usuario no", () => {
  const config = { theme: "preset-1", themes: { "preset-1": { base: "glass" } } }
  const cards = Appearance.cards(["preset-1", "paper"], config, helpers(), {
    paper: { id: "paper", name: "Paper", canvasTint: "", surfaceTint: 0.5, inkTint: "", accentTint: "", radius: 1, surfaceAlpha: 1, borderAlpha: 0, rowAlpha: 0 }
  })
  eq(cards[0].removable, true)
  eq(cards[1].removable, false)
})

test("sin helpers falla con un mensaje claro", () => {
  let message = ""
  try { Appearance.cards([], null) } catch (error) { message = String(error.message || error) }
  eq(message.indexOf("helpers") !== -1, true)
})

test("ids inválidos no rompen", () => {
  eq(Appearance.cards(null, null, helpers()).length, 0)
  eq(Appearance.cards(["x"], null, helpers())[0].current, false)
})

summary("appearance.test.js")
