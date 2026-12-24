# Publicar una versión

Checklist local para sacar una versión y sincronizar el espejo. Sin CI ni tags
automáticos; la estrategia de versiones está en [`versionado.md`](versionado.md).

- **Propósito**: fijar los pasos y comprobaciones antes de etiquetar.
- **Estado**: vigente.
- **Última revisión**: 2026-12-24.
- **Verificación**: `./scripts/check.sh`.

Luma no tiene CI ni runners. El release se hace en local, con el árbol limpio y la suite en
verde. El remoto canónico es `origin` (`git.alpyr.net`); GitHub es un espejo para quien llega
desde allí. Este documento es la lista de comprobación; no ejecuta nada por sí solo.

## Antes de etiquetar

```bash
./scripts/check.sh
git status --short
git remote -v
git log --oneline origin/main..main
```

- `manifest.json` y `CHANGELOG.md` deben coincidir en versión y fecha.
- No debe haber secretos, tokens, `.env` ni claves en el árbol ni en el diff:
  `git grep -nE 'BEGIN (OPENSSH|RSA) PRIVATE KEY|api[_-]?key|secret|password'`.
- El árbol debe estar limpio. Si hay cambios, se commitean o se apartan antes del tag.

## Versión y tag

```bash
# editar manifest.json y CHANGELOG.md
git add manifest.json CHANGELOG.md
git commit -m "chore: versión 0.1.4"
git tag -a v0.1.4 -m "Luma 0.1.4"
```

El tag es anotado y va sobre `main`. No se etiqueta un commit que no haya pasado
`./scripts/check.sh`.

## Push

Solo con confirmación explícita del autor:

```bash
git push origin main
git push origin v0.1.4
```

Después, comprobar que la URL de instalación del README responde y que
`git ls-remote --tags origin` muestra el tag.

## Espejo en GitHub (necesario para el marketplace)

El remoto principal es `origin` (`git.alpyr.net`) y sigue siendo el canónico del desarrollo.
El listing y `omarchy plugin add` usan el repo público de GitHub, así que el README solo muestra
esa URL de instalación. Para sincronizar el espejo:

```bash
git remote add github git@github.com:Angel-JASG/luma.git
git push github main
git push github v0.1.4
```

Los tags se hacen en el canónico y se empujan después a GitHub. Antes de enviar el listing,
comprueba que el espejo tiene el mismo commit:

```bash
git rev-parse v0.1.4^{commit}
git ls-remote https://github.com/Angel-JASG/luma.git v0.1.4
```

El marketplace valida un SHA exacto del repo público; un espejo sin actualizar explica que una
instalación desde GitHub siga viendo la galería vieja aunque el canónico ya tenga temas nuevos.

## Después de publicar

- Comprobar `luma update --yes` en una instalación existente: debe traer el plugin nuevo y
  refrescar los binarios sin tocar keybind ni config. Sin `--yes`, el comando muestra los
  commits y pide confirmación; sin TTY falla con un mensaje que indica la flag. Si no hay
  commits nuevos, termina con éxito y no pregunta nada.
- Recordar que `omarchy plugin update` sólo avanza con fast-forward; si el usuario editó el
  plugin, el comando falla y hay que revisar esos cambios en vez de borrarlos.
- Si Ajustes no refresca la galería tras actualizar, `omarchy restart shell` recarga el QML.

## Qué no se hace

- No se publica una versión con la suite en rojo.
- No se reescribe `main` ni se borran tags publicados.
- No se suben capturas con el escritorio, el wallpaper o datos del usuario sin revisarlas.
- No hay CI, workflows ni gates remotos: la verificación es local.
