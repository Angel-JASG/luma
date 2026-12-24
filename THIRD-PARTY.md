# Terceros y licencias (borrador)

Inventario de lo que Luma distribuye o invoca. El código de Luma es MIT © 2026
Angel-JASG; las licencias de abajo corresponden a sus titulares.

- **Propósito**: declarar procedencia, licencias y límites antes de 0.2.0.
- **Estado**: borrador; pendiente de revisión legal.
- **Última revisión**: 2026-12-24.
- **Verificación**: `cat LICENSE`, `cat assets/agents/NOTICE.md`, `pacman -Qi`.

## Código y marca propios

- `LICENSE`: MIT, titular `Copyright (c) 2026 Angel-JASG`. Coincide con
  `manifest.json` (`"license": "MIT"`, `"author": "Angel-JASG"`) y README.
- Los trece temas de `themes/` se crearon en este repo (`git log --format='%an'
  -- themes`: Angel Flores, Angel-JASG). No se encontró procedencia externa ni
  atribución pendiente.
- Los SVG y capturas de `assets/` se crearon en este repo (`git log --format='%an'
  -- assets`: Angel Flores, Angel-JASG).

## Fuentes e iconos incluidos

- `assets/fonts/Silkscreen-Regular.ttf`: Silkscreen, Copyright 2001 The
  Silkscreen Project Authors. Licencia SIL Open Font License 1.1; texto completo
  en `assets/fonts/OFL.txt`. Se usa solo cuando `typography.family` es `pixel`.
- `assets/agents/*.svg`: procedencia y licencia del trazo detalladas en
  [`assets/agents/NOTICE.md`](assets/agents/NOTICE.md). Cuatro trazos vienen de
  Simple Icons bajo CC0; `codex.svg` es el favicon de openai.com, con uso
  nominativo. Las marcas siguen siendo de sus titulares.

## Dependencias de runtime

Luma no empaqueta estos binarios: los invoca por argv. La función de cada una
está en `bin/luma:691-708` (`luma doctor`). Las licencias se comprobaron con
`pacman -Qi` en esta máquina; en otros sistemas pueden cambiar.

| Binario | Uso | Licencia local | Carácter |
|---|---|---|---|
| `node` | Temas de usuario y extensiones | no verificado | opcional |
| `bwrap` | Aislamiento de extensiones | LGPL-2.1-or-later | opcional, obligatoria para extensiones |
| `fd` | Búsqueda de archivos | MIT OR Apache-2.0 | opcional |
| `jq` | Protocolo `omarchy-menu-select/input` | MIT | opcional |
| `curl` | Tasas de divisas | curl | opcional |
| `qrencode` | Generación de QR | GPL | opcional |
| `ffmpeg`, `ffprobe` | Miniaturas y metadatos | GPL-3.0-only | opcional |
| `identify` (ImageMagick) | Dimensiones de imagen | ImageMagick | opcional |
| `pdfinfo` (poppler) | Páginas de PDF | ver `pacman -Qi poppler` | opcional |

`omarchy-shell`, `xdg-open`, `timeout`, `stat` y `head` son básicos en 0.1.4.
Sus licencias no se verificaron aquí. Invocar un CLI externo no lo enlaza ni lo
distribuye con Luma; cada proyecto mantiene su propia licencia.

## Pendiente para F1

- Si F1 enlaza Qt6 dinámicamente, aplicarán las licencias de Qt (LGPL) y de
  `layer-shell-qt`. No se afirma nada más hasta verificar el enlazado real.
- De Tinycast solo se toman ideas de diseño. Según el plan, Tinycast es
  AGPL-3.0; esa licencia no se verificó en este repo. Nunca se copia código.
  El MIT de Luma es compatible con ideas, no con copiar implementación.
- Revisar licencias de dependencias en cada plataforma soportada por F4.
