# Contrato y vectores dorados

`core/` en Node es el oráculo de Luma hasta F3. Los vectores congelan sus
entradas y salidas para comprobar que el núcleo Rust reproduce cada caso.

- **Propósito**: fijar el comportamiento observable de los módulos puros.
- **Estado**: vigente para F0; oráculo en Node, sin QML ni Quickshell.
- **Última revisión**: 2026-12-24.
- **Verificación**: `node tests/vectors.test.js`.

## Formato

Cada archivo de `contract/vectors/` corresponde a un módulo de `core/`:

```json
{
  "module": "core/Calc.js",
  "cases": [
    { "name": "suma", "fn": "evaluate", "args": ["10 + 10"], "expect": { "ok": true, "value": 20 } }
  ]
}
```

Los argumentos admiten referencias que `contract/resolve.js` resuelve antes
de llamar. `{"$lib": "core/Calc.js"}` carga un módulo; añadir `"$fn": "format"`
en el mismo objeto selecciona una función suya. `{"$mock": "strings"}` aporta
un `t(key)` que devuelve la clave sin traducir.

## Regla de oro

- `contract/cases.js` define los casos; `contract/vectors/*.json` guarda las
  salidas congeladas.
- `node contract/generate-vectors.js` regenera los vectores desde `core/`.
  Solo se ejecuta al crear o cambiar el contrato de forma intencional.
- `node contract/generate-vectors.js --check` detecta casos añadidos, borrados
  o salidas desfasadas sin escribir nada.
- `node tests/vectors.test.js` compara el oráculo contra los vectores, sin
  regenerarlos. Si falla, cambió `core/` o un vector.

F3 debe reproducir estos casos sin tocar los archivos de `contract/vectors/`.
Para f64 (por ejemplo `Math.PI` o tasas), la comparación en Rust usa tolerancia
de `1e-12`; en Node se compara el JSON exacto del oráculo.
