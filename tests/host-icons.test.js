#!/usr/bin/env node
// node tests/host-icons.test.js

const { test, eq, summary } = require("./harness")
const Icons = require("../host/Icons")

test("clasifica extensiones a iconos", () => {
  eq(Icons.forPath("/tmp/a.png"), "image")
  eq(Icons.forPath("/tmp/a.mp4"), "video")
  eq(Icons.forPath("/tmp/a.pdf"), "pdf")
  eq(Icons.forPath("/tmp/a.rs"), "code")
  eq(Icons.forPath("/tmp/a.txt"), "text")
  eq(Icons.forPath("/tmp/Makefile"), "file")
})

test("clasifica filas de accion", () => {
  eq(Icons.forRow({ kind: "calc" }), "calc")
  eq(Icons.forRow({ kind: "currency" }), "currency")
  eq(Icons.forRow({ kind: "app" }), "app")
  eq(Icons.forRow({ kind: "setting" }), "settings")
})

test("genera data URI SVG teñido y sanea el color", () => {
  const uri = Icons.uri("calc", "#4de2ff")
  eq(uri.startsWith("data:image/svg+xml;utf8,<svg"), true)
  eq(uri.includes("fill='%234de2ff'"), true)
  eq(Icons.uri("calc", "rgba(255,0,0,0.5)").includes("%238fe6c6"), true)
  eq(Icons.uri("desconocido", "no-color").includes("%238fe6c6"), true)
  eq(Icons.uri("constructor", "#112233").includes("%23112233"), true)
})

summary("iconos del anfitrion")
