#!/usr/bin/env node
// Genera docs/parity.md desde el menú real de Omarchy. Uso:
//   node scripts/parity.js > docs/parity.md
//
// No se ejecuta en runtime: es una herramienta de mantenimiento para que la
// tabla no se invente filas ni deje acciones sin decisión.

const fs = require("fs")
const path = require("path")
const OmarchyMenu = require("../core/OmarchyMenu.js")

const omarchyPath = process.env.OMARCHY_PATH || "/usr/share/omarchy"
const menuPath = path.join(omarchyPath, "default/omarchy/omarchy-menu.jsonc")
const translationPath = path.join(omarchyPath, "default/i18n/es-MX/menu.json")

const definition = OmarchyMenu.parseDefinition(fs.readFileSync(menuPath, "utf8"))
let translations = {}
try {
  translations = JSON.parse(fs.readFileSync(translationPath, "utf8"))
} catch (error) {
  translations = {}
}

function labelFor(id, entry) {
  const translated = translations[id]
  if (translated && typeof translated.label === "string") return translated.label
  if (entry && typeof entry.label === "string") return entry.label
  return id
}

function topLevel(id) {
  const dot = id.indexOf(".")
  return dot === -1 ? id : id.slice(0, dot)
}

function hasCondition(entry) {
  return entry && (entry.when || entry.checked || entry.disabled)
}

function describe(id, entry, ids) {
  const prefix = id + "."
  const hasChildren = ids.some(other => other.indexOf(prefix) === 0)

  if (entry.provider) {
    if (entry.provider === "apps") {
      return {
        type: "Proveedor",
        status: "Cubierto",
        decision: "Búsqueda de apps; el proveedor no se duplica"
      }
    }
    return {
      type: "Proveedor",
      status: "Aplazado",
      decision: "Requiere proveedor propio; se oculta para no dejar una fila muerta"
    }
  }

  if (typeof entry.target === "string") {
    return { type: "Enlace", status: "Cubierto", decision: "Enlace del menú" }
  }

  if (typeof entry.action === "string") {
    if (hasCondition(entry)) {
      return {
        type: "Acción",
        status: "Parcial",
        decision: "Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre"
      }
    }
    return {
      type: "Acción",
      status: "Cubierto",
      decision: "Acción de Omarchy por hyprctl dispatch exec"
    }
  }

  if (hasChildren) {
    return { type: "Grupo", status: "Cubierto", decision: "Submenú navegable" }
  }

  return { type: "Fila", status: "No cubierto", decision: "Sin acción; se revisa antes de publicar" }
}

function escapeCell(value) {
  return String(value).replace(/\|/g, "\\|").replace(/[\u2013\u2014]/g, "-")
}

const ids = Object.keys(definition).filter(id => id !== "root")
const sections = []
const seen = {}

for (const id of ids) {
  const section = topLevel(id)
  if (seen[section]) {
    seen[section].push(id)
  } else {
    seen[section] = [id]
    sections.push(section)
  }
}

let totalActions = 0
let totalProviders = 0
let totalGroups = 0
let totalPartial = 0
let totalDeferred = 0
let totalCovered = 0

const lines = []
lines.push("# Paridad con omarchy.menu")
lines.push("")
lines.push("Comparación de filas y protocolo dmenu contra el menú instalado en")
lines.push("`/usr/share/omarchy/default/omarchy/omarchy-menu.jsonc`. Se regenera con")
lines.push("`node scripts/parity.js > docs/parity.md`.")
lines.push("")
lines.push("- **Propósito**: registrar qué cubre Luma del menú de Omarchy.")
lines.push("- **Estado**: vigente para el acoplamiento actual.")
lines.push("- **Última revisión**: " + new Date().toISOString().slice(0, 10) + ".")
lines.push("- **Verificación**: `node scripts/parity.js > docs/parity.md`.")
lines.push("")
lines.push("## Resumen")
lines.push("")

for (const id of ids) {
  const entry = definition[id]
  const row = describe(id, entry, ids)
  if (row.type === "Acción") totalActions++
  if (row.type === "Proveedor") totalProviders++
  if (row.type === "Grupo") totalGroups++
  if (row.status === "Parcial") totalPartial++
  if (row.status === "Aplazado") totalDeferred++
  if (row.status === "Cubierto") totalCovered++
}

lines.push(`- Filas de Omarchy leídas: ${ids.length}.`)
lines.push(`- Acciones ejecutables: ${totalActions}.`)
lines.push(`- Proveedores: ${totalProviders}.`)
lines.push(`- Grupos y submenús: ${totalGroups}.`)
lines.push(`- Filas cubiertas: ${totalCovered}.`)
lines.push(`- Filas parciales por condiciones: ${totalPartial}.`)
lines.push(`- Filas aplazadas: ${totalDeferred}.`)
lines.push("")
lines.push("## Protocolo dmenu")
lines.push("")
lines.push("`omarchy-menu-select` y `omarchy-menu-input` hablan con `omarchy.menu`")
lines.push("enviando `mode`, `prompt`, `options`, `selected`, `multiple`,")
lines.push("`onChange`, `changeKey`, `selectionFile`, `doneFile`, `width` y")
lines.push("`maxHeight`. Luma atiende el mismo payload en `Luma.open()`.")
lines.push("")
lines.push("| Función | Estado | Decisión |")
lines.push("|---|---|---|")
lines.push("| `select` simple | Cubierto | Devuelve etiqueta y subtexto; el icono no vuelve |")
lines.push("| `select` múltiple con Apply | Cubierto | Devuelve un array JSON en orden de selección |")
lines.push("| `select` múltiple con `onChange` | Cubierto | Ejecuta un argv y acepta un array JSON de vuelta; Apply sigue visible |")
lines.push("| `selected` inicial | Cubierto | Se filtra contra las opciones y se conserva el orden |")
lines.push("| `prompt` | Cubierto | Se muestra como placeholder del campo |")
lines.push("| Opciones con icono y subtexto | Cubierto | Se separan por tabuladores como en Omarchy |")
lines.push("| `selectionFile` y `doneFile` | Cubierto | Solo dentro de `luma-menu-<token>/` con archivos `selection` y `done` |")
lines.push("| Cancelar con Esc | Cubierto | Escribe `doneFile` y desbloquea al script |")
lines.push("| `width` y `maxHeight` | Aplazado | Luma conserva su ancho de tarjeta; no cambia el layout por payload |")
lines.push("| Scripts existentes | Cubierto | `luma install` copia los shims con backup y `luma rollback` los retira |")
lines.push("")
lines.push("## Matriz de funciones")
lines.push("")
lines.push("| Área | omarchy.menu | Luma | Decisión |")
lines.push("|---|---|---|---|")
lines.push("| Apps | Proveedor `apps` | `appLibrary` del shell | Cubierto |")
lines.push("| Archivos | Búsqueda por `fd` | `fd` con ranking y preview | Cubierto |")
lines.push("| Ventanas | No es un switcher | No implementado | Descartado: el switcher es de Hyprland |")
lines.push("| Calculadora | No | Parser propio | Cubierto |")
lines.push("| Divisas | No | Frankfurter y caché | Cubierto |")
lines.push("| Unidades | No | `core/Units.js` | Cubierto |")
lines.push("| Horas | No | `core/Timezones.js` | Cubierto |")
lines.push("| QR | No | `qrencode` y caché | Cubierto |")
lines.push("| Quicklinks | No | `config.quicklinks` | Cubierto |")
lines.push("| Comandos | Acciones del menú | `>` y acciones espejo | Cubierto |")
lines.push("| Ajustes | Menú de Omarchy | Ventana propia de Luma | Cubierto |")
lines.push("| Previews | No | Archivo, código, imagen, PDF, vídeo y audio | Cubierto |")
lines.push("| `dmenu` | `omarchy-menu-select/input` | Protocolo en `Luma.open()` | Cubierto salvo medidas |")
lines.push("")
lines.push("## Filas no cubiertas")
lines.push("")
lines.push("- Proveedores `fonts`, `kernels` y `languages`: aplazados. Sin un")
lines.push("  proveedor propio no se puede abrir su contenido; se ocultan para no")
lines.push("  ofrecer una fila que no hace nada.")
lines.push("- Condiciones `when`, `checked` y `disabled`: aplazadas. Evaluarlas exige")
lines.push("  ejecutar cadenas de shell de Omarchy, algo que Luma no hace por diseño.")
lines.push("  Las filas condicionales se muestran siempre.")
lines.push("- `iconFont` y `title`: se conserva el icono por defecto y la etiqueta.")
lines.push("  No cambian la función de la fila.")
lines.push("- `width` y `maxHeight` del protocolo dmenu: aplazados por cosmética.")
lines.push("")
lines.push("## Notas de seguridad")
lines.push("")
lines.push("- `selectionFile` y `doneFile` no pueden ser rutas arbitrarias: `luma select/input`")
lines.push("  crea un directorio `0700` con `mktemp -d` y Luma solo acepta `selection` y")
lines.push("  `done` dentro de ese prefijo, con el mismo token y escritura atómica.")
lines.push("- `onChange` ejecuta un argv del script llamador, igual que el protocolo de")
lines.push("  Omarchy. No hay shell; se asume que el script es local y de confianza.")
lines.push("- Los binarios de agente se validan contra `[A-Za-z0-9][A-Za-z0-9._+-]*`;")
lines.push("  no se aceptan rutas, `.`, `..` ni nombres que empiecen por guion.")
lines.push("- La espera del CLI tiene límite (`LUMA_MENU_TIMEOUT`, 300 s por defecto) para")
lines.push("  que un lanzador caído no deje un script colgado.")
lines.push("- `luma install` gestiona solo los binarios en `~/.local/bin` y rechaza symlinks.")
lines.push("  No toca `config.json` ni `bindings.lua`: el atajo lo pone el usuario con")
lines.push("  `luma setup-keybind` o en `omarchy-menu.jsonc`.")
lines.push("")
lines.push("## Apéndice: filas de Omarchy")
lines.push("")
lines.push("| ID | Etiqueta | Tipo | Estado | Decisión |")
lines.push("|---|---|---|---|---|")

for (const section of sections) {
  lines.push("")
  lines.push(`### ${labelFor(section, definition[section])}`)
  lines.push("")
  lines.push("| ID | Etiqueta | Tipo | Estado | Decisión |")
  lines.push("|---|---|---|---|---|")
  for (const id of seen[section]) {
    const entry = definition[id] || {}
    const row = describe(id, entry, ids)
    lines.push(`| \`${escapeCell(id)}\` | ${escapeCell(labelFor(id, entry))} | ${row.type} | ${row.status} | ${escapeCell(row.decision)} |`)
  }
}

lines.push("")
lines.push("## Cómo regenerar")
lines.push("")
lines.push("```bash")
lines.push("node scripts/parity.js > docs/parity.md")
lines.push("```")
lines.push("")

process.stdout.write(lines.join("\n"))
