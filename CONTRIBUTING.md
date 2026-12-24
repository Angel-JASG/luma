# Contribuir a Luma

Gracias por mirar el código. Luma es un plugin de Omarchy y no tiene CI: la verificación se
hace en la máquina que lo ejecuta. Un cambio está listo cuando `./scripts/check.sh` pasa y la
UI se probó con una recarga real del shell.

## Antes de tocar

- Lee [`AGENTS.md`](AGENTS.md): mapa del repo, reglas de seguridad y comandos de verificación.
- El índice de docs está en [`docs/README.md`](docs/README.md); el plan vigente, en
  [`docs/versionado.md`](docs/versionado.md).
- Para temas, [`docs/theme-spec.md`](docs/theme-spec.md); para extensiones,
  [`docs/extensions.md`](docs/extensions.md).
- Requisitos: Omarchy con Quickshell, `node`, `jq` y lo que marque `luma doctor`. No hay un
  runner aparte: el repo se enlaza como plugin con
  `ln -sfn "$PWD" ~/.config/omarchy/plugins/angel-jasg.luma`.

## Dónde va cada cosa

- `core/*.js`: lógica pura, sin imports de QML. Estilo ES5 (`var`, `function`) y
  `module.exports` para que los tests la carguen con `vm`.
- `ui/*.qml`: presentación. Recibe propiedades y emite señales; no lee el estado de `Luma.qml`.
- `Luma.qml`: estado, procesos y funciones del launcher. Las dos `PanelWindow` viven en `ui/`.
- `bin/luma` y `bin/luma-toggle`: bash. Se validan con `bash -n` y tests propios.
- `i18n/{en,es,es-MX}.json`: claves nuevas en inglés y, si se traducen, también en los otros.

## Verificación

```bash
./scripts/check.sh                # tests, qmllint, JSON, bash, espacios y manifest
./tests/run-all.sh                # solo la suite
luma doctor                       # dependencias y estado
omarchy plugin validate .
omarchy restart shell             # recarga el plugin enlazado
journalctl --user -t omarchy-shell -n 100 | grep -i luma
```

`./scripts/check.sh` exige `omarchy` en `PATH`. `qmllint` se busca en `/usr/lib/qt6/bin` si no
está en `PATH`. Al añadir un `tests/*.test.js`, regístralo a mano en `tests/run-all.sh`; no hay
runner que los descubra.

## Estilo

- Comentarios y documentación en español; identificadores en inglés cuando el archivo ya lo hace.
  Sigue el idioma del archivo que edites.
- Nada de guiones largos en documentos nuevos.
- Ejecución solo por argv separado. Prohibido `sh -c`, `eval` y `Function`, salvo el escape `>`
  que el usuario teclea y confirma en la preview, y las acciones del menú de Omarchy, que son
  shell de su propio archivo y se ejecutan con `bash -lc`.
- Todo texto de archivos, red o IPC va con `textFormat: Text.PlainText`.
- Las extensiones no tienen red: `bwrap --unshare-net --unshare-pid` es obligatorio.
- No toques `~/.local/share/omarchy` ni la configuración del usuario sin backup y confirmación.

## Commits

- En español, con prefijo: `feat:`, `fix:`, `docs:`, `chore:`, `test:`, `refactor:`.
- Un commit por paso coherente; deja el árbol compilando y la suite en verde.
- `git push` y los tags solo con confirmación explícita del autor.
- No incluyas secretos, tokens, `.env` ni claves SSH.

## Extensiones y comandos

Una extensión nueva debe traer su `extension.json`, su `index.js`, permisos mínimos y un caso en
`tests/extensions*.test.js`. Si toca `scripts/extensions-host.js`, prueba también:
`bwrap` presente y ausente, red bloqueada, `files` sin `$HOME` completo y forja entre
extensiones. `commands.jsonc` es del usuario y se ejecuta fuera de `bwrap`: no lo mezcles con
extensiones.
