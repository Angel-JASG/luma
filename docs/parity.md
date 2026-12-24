# Paridad con omarchy.menu

Comparación de filas y protocolo dmenu contra el menú instalado en
`/usr/share/omarchy/default/omarchy/omarchy-menu.jsonc`. Se regenera con
`node scripts/parity.js > docs/parity.md`.

- **Propósito**: registrar qué cubre Luma del menú de Omarchy.
- **Estado**: vigente para el acoplamiento actual.
- **Última revisión**: 2026-12-24.
- **Verificación**: `node scripts/parity.js > docs/parity.md`.

## Resumen

- Filas de Omarchy leídas: 492.
- Acciones ejecutables: 410.
- Proveedores: 5.
- Grupos y submenús: 77.
- Filas cubiertas: 172.
- Filas parciales por condiciones: 316.
- Filas aplazadas: 4.

## Protocolo dmenu

`omarchy-menu-select` y `omarchy-menu-input` hablan con `omarchy.menu`
enviando `mode`, `prompt`, `options`, `selected`, `multiple`,
`onChange`, `changeKey`, `selectionFile`, `doneFile`, `width` y
`maxHeight`. Luma atiende el mismo payload en `Luma.open()`.

| Función | Estado | Decisión |
|---|---|---|
| `select` simple | Cubierto | Devuelve etiqueta y subtexto; el icono no vuelve |
| `select` múltiple con Apply | Cubierto | Devuelve un array JSON en orden de selección |
| `select` múltiple con `onChange` | Cubierto | Ejecuta un argv y acepta un array JSON de vuelta; Apply sigue visible |
| `selected` inicial | Cubierto | Se filtra contra las opciones y se conserva el orden |
| `prompt` | Cubierto | Se muestra como placeholder del campo |
| Opciones con icono y subtexto | Cubierto | Se separan por tabuladores como en Omarchy |
| `selectionFile` y `doneFile` | Cubierto | Solo dentro de `luma-menu-<token>/` con archivos `selection` y `done` |
| Cancelar con Esc | Cubierto | Escribe `doneFile` y desbloquea al script |
| `width` y `maxHeight` | Aplazado | Luma conserva su ancho de tarjeta; no cambia el layout por payload |
| Scripts existentes | Cubierto | `luma install` copia los shims con backup y `luma rollback` los retira |

## Matriz de funciones

| Área | omarchy.menu | Luma | Decisión |
|---|---|---|---|
| Apps | Proveedor `apps` | `appLibrary` del shell | Cubierto |
| Archivos | Búsqueda por `fd` | `fd` con ranking y preview | Cubierto |
| Ventanas | No es un switcher | No implementado | Descartado: el switcher es de Hyprland |
| Calculadora | No | Parser propio | Cubierto |
| Divisas | No | Frankfurter y caché | Cubierto |
| Unidades | No | `core/Units.js` | Cubierto |
| Horas | No | `core/Timezones.js` | Cubierto |
| QR | No | `qrencode` y caché | Cubierto |
| Quicklinks | No | `config.quicklinks` | Cubierto |
| Comandos | Acciones del menú | `>` y acciones espejo | Cubierto |
| Ajustes | Menú de Omarchy | Ventana propia de Luma | Cubierto |
| Previews | No | Archivo, código, imagen, PDF, vídeo y audio | Cubierto |
| `dmenu` | `omarchy-menu-select/input` | Protocolo en `Luma.open()` | Cubierto salvo medidas |

## Filas no cubiertas

- Proveedores `fonts`, `kernels` y `languages`: aplazados. Sin un
  proveedor propio no se puede abrir su contenido; se ocultan para no
  ofrecer una fila que no hace nada.
- Condiciones `when`, `checked` y `disabled`: aplazadas. Evaluarlas exige
  ejecutar cadenas de shell de Omarchy, algo que Luma no hace por diseño.
  Las filas condicionales se muestran siempre.
- `iconFont` y `title`: se conserva el icono por defecto y la etiqueta.
  No cambian la función de la fila.
- `width` y `maxHeight` del protocolo dmenu: aplazados por cosmética.

## Notas de seguridad

- `selectionFile` y `doneFile` no pueden ser rutas arbitrarias: `luma select/input`
  crea un directorio `0700` con `mktemp -d` y Luma solo acepta `selection` y
  `done` dentro de ese prefijo, con el mismo token y escritura atómica.
- `onChange` ejecuta un argv del script llamador, igual que el protocolo de
  Omarchy. No hay shell; se asume que el script es local y de confianza.
- Los binarios de agente se validan contra `[A-Za-z0-9][A-Za-z0-9._+-]*`;
  no se aceptan rutas, `.`, `..` ni nombres que empiecen por guion.
- La espera del CLI tiene límite (`LUMA_MENU_TIMEOUT`, 300 s por defecto) para
  que un lanzador caído no deje un script colgado.
- `luma install` gestiona solo los binarios en `~/.local/bin` y rechaza symlinks.
  No toca `config.json` ni `bindings.lua`: el atajo lo pone el usuario con
  `luma setup-keybind` o en `omarchy-menu.jsonc`.

## Apéndice: filas de Omarchy

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|

### Aplicaciones

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `apps` | Aplicaciones | Proveedor | Cubierto | Búsqueda de apps; el proveedor no se duplica |

### Apariencia

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `appearance` | Apariencia | Grupo | Cubierto | Submenú navegable |
| `appearance.theme` | Tema | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.background` | Fondo | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.font` | Fuente | Proveedor | Aplazado | Requiere proveedor propio; se oculta para no dejar una fila muerta |
| `appearance.icons` | Íconos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.top-bar` | Barra de menú | Grupo | Cubierto | Submenú navegable |
| `appearance.top-bar.hide` | Ocultar barra | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.show` | Mostrar barra | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.position` | Posición de barra | Grupo | Cubierto | Submenú navegable |
| `appearance.top-bar.background` | Fondo de barra | Grupo | Cubierto | Submenú navegable |
| `appearance.top-bar.background.opaque` | Barra opaca | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.background.glassy` | Barra cristalina | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.background.clear` | Barra transparente | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators` | Indicadores de barra | Grupo | Cubierto | Submenú navegable |
| `appearance.top-bar.indicators.battery-percentage-on` | Mostrar % de batería | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.battery-percentage-off` | Ocultar % de batería | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock` | Reloj | Grupo | Cubierto | Submenú navegable |
| `appearance.top-bar.indicators.clock.sunday-24h` | Domingo 14:30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.sunday-12h` | Domingo 2:30 PM | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.sunday-seconds-24h` | Domingo 14:30:05 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.sunday-seconds-12h` | Domingo 2:30:05 PM | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.time-24h` | 14:30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.time-12h` | 2:30 PM | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.date-24h` | Dom 3 may 14:30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.date-12h` | Dom 3 may 2:30 PM | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.week` | 3 may S18 2026 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.iso` | 2026-05-03 14:30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.stacked-24h` | 14 - 30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.stacked-12h` | 2 - 30 PM | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.stacked-date` | 03 may S18 '26 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.indicators.clock.stacked-time` | 14 30 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.top-bar.position.top` | Barra superior | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.top-bar.position.bottom` | Barra inferior | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.top-bar.position.left` | Barra izquierda | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.top-bar.position.right` | Barra derecha | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.dock` | Dock | Grupo | Cubierto | Submenú navegable |
| `appearance.dock.visibility` | Visibilidad del Dock | Grupo | Cubierto | Submenú navegable |
| `appearance.dock.visibility.always` | Mostrar Dock | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.visibility.first-app` | Ocultar Dock en app | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.visibility.hidden` | Ocultar Dock | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.visibility.off` | Desactivar Dock | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.background` | Fondo del Dock | Grupo | Cubierto | Submenú navegable |
| `appearance.dock.background.auto` | Dock automático | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.background.glassy` | Dock esmerilado | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.background.clear` | Dock transparente | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.position` | Posición del dock | Grupo | Cubierto | Submenú navegable |
| `appearance.dock.position.top` | Dock superior | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.position.bottom` | Dock inferior | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.position.left` | Dock izquierdo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.dock.position.right` | Dock derecho | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows` | Ventanas | Grupo | Cubierto | Submenú navegable |
| `appearance.windows.gaps-on` | Activar espacios entre ventanas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.gaps-off` | Desactivar espacios entre ventanas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.corners` | Esquinas de ventana | Grupo | Cubierto | Submenú navegable |
| `appearance.windows.corners.theme` | Esquinas del tema | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.corners.sharp` | Esquinas rectas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.corners.rounded` | Esquinas redondas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.transparency` | Opacidad de ventana | Grupo | Cubierto | Submenú navegable |
| `appearance.windows.transparency.opaque` | Ventanas opacas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.transparency.transparent` | Ventanas transparentes | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.transparency.glassy` | Ventanas cristalinas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.one-window-ratio-on` | Activar proporción de 1 ventana | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.windows.one-window-ratio-off` | Desactivar proporción de 1 ventana | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.branding` | Marca | Grupo | Cubierto | Submenú navegable |
| `appearance.branding.screensaver` | Protector de pantalla | Grupo | Cubierto | Submenú navegable |
| `appearance.branding.about` | Acerca de | Grupo | Cubierto | Submenú navegable |
| `appearance.branding.about.text` | Editar texto | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.branding.about.image` | Desde imagen | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.branding.about.default` | Restablecer predeterminado | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.branding.screensaver.text` | Editar texto | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.branding.screensaver.image` | Desde imagen | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.branding.screensaver.default` | Restablecer predeterminado | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `appearance.workspace-layout` | Distribución de espacios | Grupo | Cubierto | Submenú navegable |
| `appearance.workspace-layout.dwindle` | Mosaico | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.workspace-layout.floating` | Flotante | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.workspace-layout.scrolling` | Desplazamiento | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.animations-on` | Activar animaciones | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `appearance.animations-off` | Desactivar animaciones | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |

### Activar

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `trigger` | Activar | Grupo | Cubierto | Submenú navegable |
| `trigger.toggle` | Alternar | Grupo | Cubierto | Submenú navegable |
| `trigger.toggle.idle-lock-on` | Mantener despierto | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.idle-lock-off` | Permitir suspensión | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.notifications-on` | Activar notificaciones | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.notifications-off` | Silenciar notificaciones | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.nightlight-on` | Activar luz nocturna | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.nightlight-off` | Desactivar luz nocturna | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.screensaver-on` | Activar salvapantallas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.screensaver-off` | Desactivar salvapantallas | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.crash-capture-on` | Activar captura de fallos | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.toggle.crash-capture-off` | Captura de fallos desactivada | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.emoji` | Emoji | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.clipboard-history` | Historial del portapapeles | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.reminder` | Recordatorio | Grupo | Cubierto | Submenú navegable |
| `trigger.capture` | Capturar | Grupo | Cubierto | Submenú navegable |
| `trigger.capture.screenshot` | Captura de pantalla | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.screenrecord.stop` | Detener grabación | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.capture.screenrecord` | Grabar pantalla | Grupo | Cubierto | Submenú navegable |
| `trigger.capture.text` | Texto | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.qr` | Código QR | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.color` | Color | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.screenrecord.no-audio` | Sin audio | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.screenrecord.desktop-audio` | Con audio del escritorio | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.screenrecord.microphone` | Con audio de escritorio + micrófono | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.capture.screenrecord.webcam` | Con audio de escritorio + micrófono + webcam | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.transcode` | Transcodificar | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.share` | Compartir | Grupo | Cubierto | Submenú navegable |
| `trigger.hardware` | Hardware | Grupo | Cubierto | Submenú navegable |
| `trigger.tests` | Prueba de velocidad | Grupo | Cubierto | Submenú navegable |
| `trigger.hardware.laptop-display-on` | Pantalla de la laptop activada | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.laptop-display-off` | Pantalla de la laptop desactivada | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.mirror-display-on` | Activar modo espejo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.mirror-display-off` | Desactivar modo espejo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.hybrid-gpu-on` | Cambiar a dGPU | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.hybrid-gpu-off` | Cambiar a iGPU | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchpad-on` | Activar panel táctil | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchpad-off` | Desactivar panel táctil | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchpad-haptics` | Respuesta háptica | Grupo | Cubierto | Submenú navegable |
| `trigger.hardware.touchpad-haptics.low` | baja | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchpad-haptics.mid` | media | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchpad-haptics.high` | alta | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchscreen-on` | Activar pantalla táctil | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.hardware.touchscreen-off` | Desactivar pantalla táctil | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `trigger.reminder.set` | Crear uno | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.reminder.show` | Mostrar todos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.reminder.clear` | Borrar todos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.share.clipboard` | Portapapeles | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.share.file` | Archivo | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.share.folder` | Carpeta | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.share.receive` | Recibir | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.tests.network-speedtest` | Prueba de velocidad de red | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `trigger.tests.disk-speedtest` | Prueba de velocidad de disco | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |

### Configurar

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `setup` | Configurar | Grupo | Cubierto | Submenú navegable |
| `setup.default` | Predeterminados | Grupo | Cubierto | Submenú navegable |
| `setup.default.browser` | Navegador | Grupo | Cubierto | Submenú navegable |
| `setup.default.browser.chromium` | Chromium | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.chrome` | Chrome | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.brave` | Brave | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.brave-origin` | Brave Origin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.edge` | Edge | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.firefox` | Firefox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.zen` | Zen | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.browser.ladybird` | Ladybird | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.dictation` | Dictado | Grupo | Cubierto | Submenú navegable |
| `setup.default.dictation.hex` | Hex | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.dictation.superwhisper` | Superwhisper | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.dictation.voxtype` | Voxtype | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.terminal` | Terminal | Grupo | Cubierto | Submenú navegable |
| `setup.default.terminal.alacritty` | Alacritty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.terminal.foot` | Foot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.terminal.ghostty` | Ghostty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.terminal.kitty` | Kitty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor` | Editor | Grupo | Cubierto | Submenú navegable |
| `setup.default.editor.plain` | Simple | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.neovim` | Neovim | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.vscode` | VSCode | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.cursor` | Grok Build | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.zed` | Zed | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.sublime` | Sublime Text | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.helix` | Helix | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.vim` | Vim | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.default.editor.emacs` | Emacs | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.plugin` | Plugins | Grupo | Cubierto | Submenú navegable |
| `setup.plugin.enable` | Activar plugin | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.plugin.disable` | Desactivar plugin | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.plugin.add` | Agregar plugin | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.plugin.clone` | Clonar plugin | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.plugin.remove` | Quitar plugin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.security` | Seguridad | Grupo | Cubierto | Submenú navegable |
| `setup.git` | Git | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.config` | Configuración | Grupo | Cubierto | Submenú navegable |
| `setup.security.fingerprint` | Huella digital | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.security.fido2` | Fido2 | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.security.sshd` | SSHD | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.security.ssh-agent` | Agente SSH | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.security.sudoless-docker` | Docker sin sudo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.security.passwordless-sudo` | Sudo sin contraseña | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.security.passwordless-login` | Inicio de sesión sin contraseña | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.security.secure-boot` | Arranque seguro | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.config.hyprland` | Hyprland | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.config.hyprsunset` | Hyprsunset | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.config.xcompose` | XCompose | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.keyboard` | Teclado | Grupo | Cubierto | Submenú navegable |
| `setup.keyboard.keybindings` | Atajos de teclado | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.keyboard.inputs` | Entradas de teclado | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.keyboard.input-methods` | Métodos de entrada | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.input` | Entrada | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.region` | Región | Grupo | Cubierto | Submenú navegable |
| `setup.region.language` | Idioma | Proveedor | Aplazado | Requiere proveedor propio; se oculta para no dejar una fila muerta |
| `setup.region.formats` | Formatos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.region.timezone` | Zona horaria | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.region.edition` | Edición | Grupo | Cubierto | Submenú navegable |
| `setup.region.edition.global` | Global | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.region.edition.cn` | China | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network` | Red | Grupo | Cubierto | Submenú navegable |
| `setup.network.dns` | DNS | Grupo | Cubierto | Submenú navegable |
| `setup.network.dns.dhcp` | DHCP | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network.dns.cloudflare` | Cloudflare | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network.dns.google` | Google | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network.dns.alidns` | AliDNS | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network.dns.custom` | Personalizado | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `setup.network.hostname` | Nombre del host | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `setup.network.qr` | Código QR | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |

### Instalar

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `install` | Instalar | Grupo | Cubierto | Submenú navegable |
| `install.package` | Paquete | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.ai` | IA | Grupo | Cubierto | Submenú navegable |
| `install.cli` | CLI | Grupo | Cubierto | Submenú navegable |
| `install.ai.desktop` | Escritorio | Grupo | Cubierto | Submenú navegable |
| `install.ai.cli` | CLI | Grupo | Cubierto | Submenú navegable |
| `install.service` | Servicio | Grupo | Cubierto | Submenú navegable |
| `install.development` | Desarrollo | Grupo | Cubierto | Submenú navegable |
| `install.editor` | Editor | Grupo | Cubierto | Submenú navegable |
| `install.style` | Estilo | Grupo | Cubierto | Submenú navegable |
| `install.style.theme` | Tema | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.background` | Fondo | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.icons` | Íconos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font` | Fuente | Grupo | Cubierto | Submenú navegable |
| `install.style.font.cascadia` | Cascadia Mono | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.meslo` | Meslo LG Mono | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.fira` | Fira Code | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.victor` | Victor Code | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.bitstream` | Bitstream Vera Mono | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.iosevka` | Iosevka | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.style.font.maple` | Maple Mono CN | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming` | Juegos | Grupo | Cubierto | Submenú navegable |
| `install.browser` | Navegador | Grupo | Cubierto | Submenú navegable |
| `install.webapp` | App web | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.terminal` | Terminal | Grupo | Cubierto | Submenú navegable |
| `install.tui` | TUI | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.windows` | Windows | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.aur` | AUR | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.preinstalls` | Preinstalados | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.chromium` | Chromium | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.chrome` | Chrome | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.edge` | Edge | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.brave` | Brave | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.brave-origin` | Brave Origin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.firefox` | Firefox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.zen` | Zen | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.browser.ladybird` | Ladybird | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.1password` | 1Password | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.bitwarden` | Bitwarden | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.dropbox` | Dropbox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.dingtalk` | DingTalk | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.microsoft` | Microsoft | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.nordvpn` | NordVPN | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.notion` | Notion | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.once` | ONCE | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.signal` | Signal | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.slack` | Slack | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.tailscale` | Tailscale | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.service.wechat` | WeChat | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.vscode` | VSCode | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.cursor` | Grok Build | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.zed` | Zed | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.sublime` | Sublime Text | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.helix` | Helix | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.vim` | Vim | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.editor.emacs` | Emacs | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.terminal.alacritty` | Alacritty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.terminal.foot` | Foot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.terminal.ghostty` | Ghostty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.terminal.kitty` | Kitty | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.amp` | Amp Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.antigravity` | Antigravity Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.chatgpt` | ChatGPT Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.claude` | Claude Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.grok-bot` | Grok Bot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.herdr` | Herdr Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.hermes` | Hermes Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.lm-studio` | LM Studio | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.claude` | Claude Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.codex` | Codex | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.opencode` | OpenCode | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.amp` | Amp | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.antigravity` | Antigravity | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.copilot` | GitHub Copilot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.crush` | Crush | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.cursor` | Cursor CLI | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.deepseek` | DeepSeek Harness | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.devin` | Devin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.freebuff` | Freebuff | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.grok` | Grok Build | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.kilo` | Kilo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.kimi` | Kimi Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.minimax` | MiniMax Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.muse` | Muse Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.oh-my-pi` | Oh My Pi | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.ori` | Ori | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.qwen` | Qwen Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.cli.ollama` | Ollama | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.cli.basecamp` | Basecamp | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.cli.cloudflare` | Cloudflare | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.cli.github` | GitHub | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.cli.hey` | HEY | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.cli.hunk` | Hunk | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.openclaw` | OpenClaw | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.opencode` | OpenCode Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.perplexity` | Perplexity | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.ai.desktop.t3-code` | T3 Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.steam` | Steam | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.epic` | Epic Games | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.retroarch` | RetroArch | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.minecraft` | Minecraft | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.vibes` | Game Vibes | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.gaming.geforce-now` | NVIDIA GeForce NOW | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.xbox-cloud` | Xbox Cloud Gaming | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.xbox-controllers` | Controles Xbox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.moonlight` | Moonlight | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.battlenet` | Battle.net | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.lutris` | Lutris | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.heroic` | Heroic Launcher | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.gaming.retro-launcher` | Lanzador de juegos RetroArch | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.gaming.tools` | Herramientas gaming | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.rails` | Ruby on Rails | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.docker-dbs` | Docker DB | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `install.development.javascript` | JavaScript | Grupo | Cubierto | Submenú navegable |
| `install.development.go` | Go | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.php` | PHP | Grupo | Cubierto | Submenú navegable |
| `install.development.python` | Python | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.elixir` | Elixir | Grupo | Cubierto | Submenú navegable |
| `install.development.zig` | Zig | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.rust` | Rust | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.java` | Java | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.dotnet` | .NET | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.ocaml` | OCaml | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.clojure` | Clojure | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.scala` | Scala | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.javascript.node` | Node.js | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.javascript.bun` | Bun | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.javascript.deno` | Deno | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.php.php` | PHP | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.php.laravel` | Laravel | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.php.symfony` | Symfony | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.elixir.elixir` | Elixir | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `install.development.elixir.phoenix` | Phoenix | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |

### Quitar

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `remove` | Quitar | Grupo | Cubierto | Submenú navegable |
| `remove.package` | Paquete | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `remove.ai` | IA | Grupo | Cubierto | Submenú navegable |
| `remove.cli` | CLI | Grupo | Cubierto | Submenú navegable |
| `remove.ai.desktop` | Escritorio | Grupo | Cubierto | Submenú navegable |
| `remove.ai.cli` | CLI | Grupo | Cubierto | Submenú navegable |
| `remove.dictation` | Dictado | Grupo | Cubierto | Submenú navegable |
| `remove.service` | Servicios | Grupo | Cubierto | Submenú navegable |
| `remove.development` | Desarrollo | Grupo | Cubierto | Submenú navegable |
| `remove.theme` | Tema | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `remove.icons` | Íconos | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `remove.gaming` | Juegos | Grupo | Cubierto | Submenú navegable |
| `remove.browser` | Navegador | Grupo | Cubierto | Submenú navegable |
| `remove.webapp` | App web | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.tui` | TUI | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.windows` | Windows | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.preinstalls` | Preinstalados | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.security` | Seguridad | Grupo | Cubierto | Submenú navegable |
| `remove.factory-reset` | Restablecimiento de fábrica | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.security.fingerprint` | Huella digital | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.security.fido2` | Fido2 | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.security.sshd` | SSHD | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.security.sudoless-docker` | Docker sin sudo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.hermes` | Hermes Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.chromium` | Chromium | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.chrome` | Chrome | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.edge` | Edge | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.brave` | Brave | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.brave-origin` | Brave Origin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.firefox` | Firefox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.zen` | Zen | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.browser.ladybird` | Ladybird | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.service.1password` | 1Password | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.service.dropbox` | Dropbox | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.service.tailscale` | Tailscale | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.service.microsoft` | Microsoft | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.service.ssh-agent` | Agente SSH | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.amp` | Amp Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.antigravity` | Antigravity Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.chatgpt` | ChatGPT Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.claude` | Claude Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.dictation.hex` | Hex | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.dictation.superwhisper` | Superwhisper | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.dictation.voxtype` | Voxtype | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.grok-bot` | Grok Bot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.lm-studio` | LM Studio | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.claude` | Claude Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.codex` | Codex | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.opencode` | OpenCode | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.amp` | Amp | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.antigravity` | Antigravity | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.copilot` | GitHub Copilot | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.crush` | Crush | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.cursor` | Cursor CLI | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.deepseek` | DeepSeek Harness | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.devin` | Devin | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.freebuff` | Freebuff | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.grok` | Grok Build | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.kilo` | Kilo | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.kimi` | Kimi Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.minimax` | MiniMax Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.muse` | Muse Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.oh-my-pi` | Oh My Pi | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.ori` | Ori | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.qwen` | Qwen Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.cli.ollama` | Ollama | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.cli.basecamp` | Basecamp | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.cli.cloudflare` | Cloudflare | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.cli.github` | GitHub | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.cli.hey` | HEY | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.cli.hunk` | Hunk | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.openclaw` | OpenClaw | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.opencode` | OpenCode Desktop | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.perplexity` | Perplexity | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.ai.desktop.t3-code` | T3 Code | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.steam` | Steam | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.epic` | Epic Games | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.retroarch` | RetroArch | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.minecraft` | Minecraft | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.geforce-now` | NVIDIA GeForce NOW | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.xbox-cloud` | Xbox Cloud Gaming | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.xbox-controllers` | Controles Xbox (󰂯) | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.moonlight` | Moonlight | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.battlenet` | Battle.net | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.lutris` | Lutris | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.heroic` | Heroic Launcher | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.vibes` | Game Vibes Game | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.gaming.tools` | Herramientas gaming | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.rails` | Ruby on Rails | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.javascript` | JavaScript | Grupo | Cubierto | Submenú navegable |
| `remove.development.go` | Go | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.php` | PHP | Grupo | Cubierto | Submenú navegable |
| `remove.development.python` | Python | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.elixir` | Elixir | Grupo | Cubierto | Submenú navegable |
| `remove.development.zig` | Zig | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.rust` | Rust | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.java` | Java | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.dotnet` | .NET | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.ocaml` | OCaml | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.clojure` | Clojure | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.scala` | Scala | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.javascript.node` | Node.js | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.javascript.bun` | Bun | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.javascript.deno` | Deno | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.php.php` | PHP | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.php.laravel` | Laravel | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.php.symfony` | Symfony | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.elixir.elixir` | Elixir | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `remove.development.elixir.phoenix` | Phoenix | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |

### Actualizar

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `update` | Actualizar | Grupo | Cubierto | Submenú navegable |
| `update.omarchy` | Omarchy | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.channel` | Canal | Grupo | Cubierto | Submenú navegable |
| `update.kernel` | Kernel | Proveedor | Aplazado | Requiere proveedor propio; se oculta para no dejar una fila muerta |
| `update.config` | Configuración | Grupo | Cubierto | Submenú navegable |
| `update.themes` | Temas extra | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.icons` | Íconos extra | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.games` | Game Vibes Games | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.process` | Proceso | Grupo | Cubierto | Submenú navegable |
| `update.hardware` | Hardware | Grupo | Cubierto | Submenú navegable |
| `update.firmware` | Firmware | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.password` | Contraseña | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.time` | Hora | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.channel.stable` | Estable | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.channel.rc` | RC | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.channel.edge` | Edge | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.channel.dev` | Dev | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `update.process.browser` | Navegador | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.process.hyprsunset` | Hyprsunset | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.process.shell` | Shell | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.config.hyprland` | Hyprland | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.config.hyprsunset` | Hyprsunset | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.config.tmux` | Tmux | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.config.shell` | Shell | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.config.dock` | Dock | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.hardware.audio` | Audio | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.hardware.wifi` | Wi-Fi | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.hardware.bluetooth` | Bluetooth | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `update.hardware.trackpad` | Panel táctil | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |

### Aprender

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `learn` | Aprender | Grupo | Cubierto | Submenú navegable |
| `learn.keybindings` | Atajos de teclado | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `learn.omarchy` | Omarchy | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `learn.hyprland` | Hyprland | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `learn.herdr-keybindings` | Herdr | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `learn.community` | Comunidad | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |

### Sistema

| ID | Etiqueta | Tipo | Estado | Decisión |
|---|---|---|---|---|
| `system` | Sistema | Grupo | Cubierto | Submenú navegable |
| `system.about` | Acerca de | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `system.screensaver` | Protector de pantalla | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `system.lock` | Bloquear | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `system.suspend` | Suspender | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `system.hibernate` | Hibernar | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `system.logout` | Cerrar sesión | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `system.snapshots` | Instantáneas | Proveedor | Aplazado | Requiere proveedor propio; se oculta para no dejar una fila muerta |
| `system.snapshots.restore` | Restaurar esta instantánea | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `system.reboot` | Reiniciar | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |
| `system.firmware` | Reiniciar a BIOS | Acción | Parcial | Acción de Omarchy por hyprctl; condición no evaluada, se muestra siempre |
| `system.shutdown` | Apagar | Acción | Cubierto | Acción de Omarchy por hyprctl dispatch exec |

## Cómo regenerar

```bash
node scripts/parity.js > docs/parity.md
```
