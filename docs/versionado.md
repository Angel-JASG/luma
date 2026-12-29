# Versionado y alcance de 0.2.0

SemVer para Luma y alcance cerrado de la próxima versión. La versión actual es
0.1.4 (`manifest.json`); 0.2.0 se publica al cerrar F1. No se cambia el
manifiesto en F0.

- **Propósito**: fijar qué sube la versión y qué entra en 0.2.0.
- **Estado**: vigente.
- **Última revisión**: 2026-12-28.
- **Verificación**: `cat manifest.json`, `./scripts/check.sh`.

## Estrategia SemVer

`MAJOR.MINOR.PATCH`, con `0.y.z` mientras la app independiente no esté cerrada.

- **PATCH**: correcciones y cambios de documentación que no rompen contratos.
- **MINOR**: nuevas capacidades, cambios de arquitectura o migración de datos.
  Dentro de `0.y.z`, un MINOR puede romper compatibilidad; se anota en el
  CHANGELOG.
- **MAJOR**: `1.0.0` solo cuando F4 pase la puerta GPUI, los adaptadores
  macOS/Windows y los presupuestos de rendimiento.

Reglas de publicación:

- `CHANGELOG.md` sigue Keep a Changelog, con fecha y enlaces de comparación.
- `manifest.json` y `CHANGELOG.md` deben coincidir antes de etiquetar.
- El tag es anotado `vX.Y.Z` sobre `main` y se etiqueta solo con
  `./scripts/check.sh` en verde.
- `origin` (`git.alpyr.net`) es canónico; GitHub es espejo. `git push` y tags
  solo en modo release y con confirmación explícita.
- Sin CI, workflows ni gates remotos: la verificación es local. El checklist
  operativo está en [`release.md`](release.md).

## Alcance de 0.2.0 (cierre de F1)

Luma deja de ser plugin de `omarchy-shell` y pasa a anfitrión Linux
independiente. Renderer Qt6/QML con `layer-shell-qt`; GPUI queda tras la puerta
numérica de F4.

- Anfitrión propio en Linux Wayland, con desenfoque gestionado sin Hyprland.
- `Luma.qml` partido en hojas; cero imports de Omarchy.
- `core/` congelado como oráculo y ejecutable en Node sin Quickshell.
- Vectores dorados en `contract/vectors/`: 136 casos de 19 módulos, verificados
  con `node tests/vectors.test.js`; 97 aserciones en `HostBridge::selfTest` y
  13 casos en `tests/host-theme.test.js`, todo dentro de `./scripts/check.sh`.
- En F1, `HostBridge::config()` activa tres features (`files`, `previews`,
  `calc`) sin tocar `core/Config.js`, que conserva las 15 activas de 0.1.4;
  Ajustes ofrece las 15 y el usuario activa las implementadas a mano.
- Sin telemetría, sin red salvo la consulta HTTPS de divisas y sin CI.
- Presupuestos de F1: arranque frío ≤300 ms (límite 400), caliente ≤120 ms,
  PSS idle ≤64 MiB (medido 56 MiB; el mínimo de Qt6 Quick supera los 40 MiB
  iniciales), tecla a acción p95 ≤10 ms.

Queda fuera de 0.2.0: Store local (F2), núcleo Rust y `luma-cutout` (F3), GPUI
y adaptadores macOS/Windows (F4).

## Fases posteriores

| Fase | Cierre | Contenido | Versión |
|---|---|---|---|
| F0 | 07-ene | Contrato, repo independiente, oráculo en Node, vectores | sin bump |
| F1 | 04-feb | Anfitrión Linux, cero acoplamiento Omarchy | 0.2.0 |
| F2 | 25-feb | Store local declarativo y permisos sin `net` | 0.3.0 prevista |
| F3 | 25-mar | Núcleo Rust con paridad y `luma-cutout` | 0.4.0 prevista |
| F4 | 01-abr | Puerta GPUI y macOS/Windows | 1.0.0 solo si pasa todo |

Las versiones de F2 a F4 son previsiones, no compromisos de fecha.
