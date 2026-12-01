#!/usr/bin/env node
// node tests/borderpath.test.js

const { loadLibrary, test, eq, near, summary } = require("./harness")
const BorderPath = loadLibrary("core/BorderPath.js")

test("perímetro de un rectángulo sin radio", () => {
  eq(BorderPath.perimeterLength(100, 50, 0), 300)
})

test("perímetro con esquinas redondeadas", () => {
  const expected = 2 * 80 + 2 * 30 + 2 * Math.PI * 10
  near(BorderPath.perimeterLength(100, 50, 10), expected, 0.001)
})

test("el radio se limita a la mitad del lado corto", () => {
  near(BorderPath.perimeterLength(100, 50, 999), BorderPath.perimeterLength(100, 50, 25), 0.0001)
})

test("puntos conocidos en el perímetro", () => {
  eq(BorderPath.pointAt(100, 50, 0, 0), { x: 0, y: 0 })
  eq(BorderPath.pointAt(100, 50, 0, 0.25), { x: 75, y: 0 })
  eq(BorderPath.pointAt(100, 50, 0, 0.5), { x: 100, y: 50 })
  eq(BorderPath.pointAt(100, 50, 0, 0.75), { x: 25, y: 50 })
})

test("con radio, arranca tras la curva y no se sale del rectángulo", () => {
  eq(BorderPath.pointAt(100, 50, 10, 0), { x: 10, y: 0 })
  for (let i = 0; i <= 200; i++) {
    const point = BorderPath.pointAt(120, 60, 12, i / 200)
    if (!(point.x >= -0.001 && point.x <= 120.001)) throw new Error("x fuera: " + JSON.stringify(point))
    if (!(point.y >= -0.001 && point.y <= 60.001)) throw new Error("y fuera: " + JSON.stringify(point))
    if (!isFinite(point.x) || !isFinite(point.y)) throw new Error("punto no finito en t=" + i / 200)
  }
})

test("el recorrido cierra el círculo", () => {
  eq(BorderPath.pointAt(100, 50, 8, 1), BorderPath.pointAt(100, 50, 8, 0))
  eq(BorderPath.pointAt(100, 50, 8, 2.5), BorderPath.pointAt(100, 50, 8, 0.5))
})

test("tamaños degenerados no producen NaN", () => {
  eq(BorderPath.pointAt(0, 0, 0, 0.3), { x: 0, y: 0 })
  eq(BorderPath.pointAt(-5, -5, -1, 0.3), { x: 0, y: 0 })
})

summary("borderpath.test.js")
