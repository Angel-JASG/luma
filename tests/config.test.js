#!/usr/bin/env node
// node tests/config.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Config = loadLibrary("core/Config.js")

test("sin archivo o con basura, todo por defecto", () => {
  eq(Config.merge("").theme, "glass")
  eq(Config.merge("no json").preview, "expand")
  eq(Config.merge("{}").features.files, true)
  eq(Config.merge(null).animations, true)
})

test("parcial: sólo lo que se escribe cambia", () => {
  const c = Config.merge('{"theme":"graphite","features":{"files":false}}')
  eq(c.theme, "graphite")
  eq(c.features.files, false)
  eq(c.features.calc, true)
})

test("valores inválidos se ignoran", () => {
  eq(Config.merge('{"preview":"raro"}').preview, "expand")
  eq(Config.merge('{"theme":5}').theme, "glass")
  eq(Config.merge('{"features":{"web":"no"}}').features.web, true)
})

test("displayName se recorta y tiene tope", () => {
  eq(Config.merge('{"displayName":"  Angel Flores  "}').displayName, "Angel Flores")
  eq(Config.merge('{"displayName":5}').displayName, "")
  eq(Config.merge(JSON.stringify({ displayName: "x".repeat(80) })).displayName.length, 40)
})

test("enabled respeta los interruptores", () => {
  const c = Config.merge('{"features":{"previews":false}}')
  eq(Config.enabled(c, "previews"), false)
  eq(Config.enabled(c, "calc"), true)
  eq(Config.enabled(null, "calc"), true)
})

test("los tres modos de preview", () => {
  eq(Config.merge('{"preview":"fixed"}').preview, "fixed")
  eq(Config.merge('{"preview":"off"}').preview, "off")
})

test("los quicklinks sólo aceptan http(s)", () => {
  const c = Config.merge('{"quicklinks":{"@ok":"https://x.dev","@file":"file:///etc/passwd","@flag":"--help"}}')
  eq(Object.keys(c.quicklinks), ["@ok"])
})

test("el orden de resultados por defecto es apps, configuración, archivos", () => {
  eq(Config.merge("{}").resultOrder, ["apps", "config", "files"])
  eq(Config.merge('{"resultOrder":["files","apps","config"]}').resultOrder,
    ["files", "apps", "config"])
  eq(Config.merge('{"resultOrder":["apps","apps","files"]}').resultOrder,
    ["apps", "config", "files"])
  eq(Config.merge('{"resultOrder":"raro"}').resultOrder, ["apps", "config", "files"])
})

test("arrangeGroups respeta el orden guardado y omite grupos vacíos", () => {
  const buckets = { apps: ["a"], config: ["c"], files: ["f"] }
  eq(Config.arrangeGroups(buckets, ["apps", "config", "files"]), ["a", "c", "f"])
  eq(Config.arrangeGroups(buckets, ["files", "apps", "config"]), ["f", "a", "c"])
  eq(Config.arrangeGroups({ apps: ["a"], config: [], files: [] }, ["files", "config", "apps"]), ["a"])
})

test("__proto__ en themes o quicklinks no reescribe prototipos", () => {
  const c = Config.merge('{"themes":{"__proto__":{"base":"glass"}},"quicklinks":{"__proto__":"https://x.dev"}}')
  eq(Object.prototype.hasOwnProperty.call(c.themes, "__proto__"), false)
  eq(Object.keys(c.themes).length, 0)
  eq(Object.keys(c.quicklinks).length, 0)
})

summary("config.test.js")
