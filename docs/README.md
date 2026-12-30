# Documentación de Luma

Índice único de docs. Aquí está cada documento vigente, su estado y cuándo
conviene abrirlo. Las decisiones del plan maestro están en `versionado.md`.

Hoy Luma se ejecuta de dos formas: el **plugin 0.1.4 de `omarchy-shell`**, que
es la versión publicada e instalable, y el **anfitrión independiente F1**
(`luma-host 0.2.0-dev`, en `host/`), que corre en Wayland con Qt6 y
`layer-shell-qt` sin Omarchy y aún no se publica. El resumen comparado está en
[`../README.md`](../README.md).

- **Propósito**: orientar al lector sin duplicar contenido entre archivos.
- **Estado**: vigente.
- **Última revisión**: 2026-12-30.
- **Verificación**: `./scripts/check.sh` (incluye `tests/host.test.sh`).

## Vigente

- [`versionado.md`](versionado.md): SemVer, estrategia de versiones y alcance de 0.2.0.
- [`f1-plan.md`](f1-plan.md): estado de F1, anfitrión Linux y pendientes del corte.
- [`decisiones-seguridad.md`](decisiones-seguridad.md): shell, `commands.jsonc`,
  rutas y checklist de F0.
- [`00-investigacion.md`](00-investigacion.md): hechos medidos del shell de Omarchy.
- [`parity.md`](parity.md): cobertura frente a `omarchy-menu` y protocolo dmenu.
- [`extensions.md`](extensions.md): comandos propios y extensiones aisladas.
- [`theme-spec.md`](theme-spec.md): formato del `theme.jsonc` y tokens.
- [`theme-guide.md`](theme-guide.md): flujo práctico y prompt para crear temas.
- [`release.md`](release.md): checklist local para etiquetar y publicar.

## Anfitrión F1 (en desarrollo)

- [`../host/CMakeLists.txt`](../host/CMakeLists.txt): build de `luma-host` con
  Qt6 Quick y `layer-shell-qt`.
- `bash tests/host.test.sh` compila y corre `--version`, `--check-qml` y
  `--self-test` (97 aserciones de `HostBridge`).
- `node tests/host-theme.test.js` y `node tests/host-icons.test.js` prueban el
  intérprete de temas y los SVG del anfitrión sin QML.

## Histórico

- [`historial/01-arquitectura-y-plan.md`](historial/01-arquitectura-y-plan.md):
  propuesta de fase 0. No describe el código actual.

## Fuera de `docs/`

- [`../README.md`](../README.md): instalación, uso y estado del proyecto.
- [`../AGENTS.md`](../AGENTS.md): mapa del repo y reglas para agentes.
- [`../CONTRIBUTING.md`](../CONTRIBUTING.md): cómo contribuir y verificar.
- [`../SECURITY.md`](../SECURITY.md): cómo reportar vulnerabilidades.
- [`../THIRD-PARTY.md`](../THIRD-PARTY.md): inventario de terceros y licencias.
- [`../contract/README.md`](../contract/README.md): oráculo Node y vectores dorados.
- [`../CHANGELOG.md`](../CHANGELOG.md): historial de versiones.
- [`config.example.json`](config.example.json): ejemplo de configuración.
