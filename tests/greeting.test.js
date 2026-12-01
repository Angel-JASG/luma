#!/usr/bin/env node
// node tests/greeting.test.js

const { loadLibrary, test, eq, summary } = require("./harness")
const Greeting = loadLibrary("core/Greeting.js")

test("slug de usuario a nombre propio", () => {
  eq(Greeting.displayName("angel-flores"), "Angel Flores")
  eq(Greeting.displayName("ANGEL"), "ANGEL")
  eq(Greeting.displayName("  "), "")
  eq(Greeting.displayName("a.b_c"), "A B C")
})

test("saludo por horas", () => {
  eq(Greeting.greetingKey(0), "night")
  eq(Greeting.greetingKey(5), "night")
  eq(Greeting.greetingKey(6), "morning")
  eq(Greeting.greetingKey(11), "morning")
  eq(Greeting.greetingKey(12), "afternoon")
  eq(Greeting.greetingKey(18), "afternoon")
  eq(Greeting.greetingKey(19), "evening")
  eq(Greeting.greetingKey(23), "evening")
  eq(Greeting.greetingKey(24), "night")
})

test("entrada inválida cae al saludo de mediodía", () => {
  eq(Greeting.greetingKey(undefined), "afternoon")
  eq(Greeting.greetingKey("x"), "afternoon")
})

test("relleno del saludo", () => {
  eq(Greeting.greetingText("Buenos días, %1", "Angel Flores"), "Buenos días, Angel Flores")
  eq(Greeting.greetingText("Good morning, %1", ""), "Good morning")
  eq(Greeting.greetingText("Buenas tardes, %1", ""), "Buenas tardes")
})

summary("greeting.test.js")
