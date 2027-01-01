# Repositorio F-Droid de cloudless.club

<p align="center">
  <a href="README.es.md">Español</a> |
  <a href="README.md">English</a>
</p>

El repositorio F-Droid de las apps Android de cloudless.club, compiladas y
firmadas por su desarrollador:

| App | Código fuente |
|-----|---------------|
| Allo, un CRM personal | [gnacho/allo](https://github.com/gnacho/allo) |
| CameraRoll, galería de fotos con copia en Nextcloud u OpenCloud | [gnacho/cameraroll](https://github.com/gnacho/cameraroll) |
| Galería Kotlin, galería y editor de fotos locales | [gnacho/gallery](https://github.com/gnacho/gallery) |
| ocnews, lector RSS para OpenCloud y Nextcloud News | [gnacho/ocnews-android](https://github.com/gnacho/ocnews-android) |
| ocnotes, notas para OpenCloud y Nextcloud Notes | [gnacho/ocnotes-android](https://github.com/gnacho/ocnotes-android) |
| ocphotos, fotos para OpenCloud | [gnacho/ocphotos-android](https://github.com/gnacho/ocphotos-android) |
| ocphotos dev, builds de prueba de ocphotos (pueden fallar) | [gnacho/ocphotos-android](https://github.com/gnacho/ocphotos-android) |
| revela, editor de fotos sin conexión estilo Snapseed | [gnacho/revela](https://github.com/gnacho/revela) |

## Añadirlo a tu cliente F-Droid

En F-Droid, Droid-ify o Neo Store, añade el repositorio

```
https://fdroid.cloudless.club/repo
```

con la huella

```
A48781F4D34B36BD22F64093BEFD5AA184047E42388758EFD7167FD224176F4A
```

o, desde el móvil, abre
[este enlace](fdroidrepos://fdroid.cloudless.club/repo?fingerprint=A48781F4D34B36BD22F64093BEFD5AA184047E42388758EFD7167FD224176F4A).
En [fdroid.cloudless.club](https://fdroid.cloudless.club) tienes su código QR.

Cada app es el mismo APK que su release de GitHub, firmado con la misma llave
(de Allo y revela se sirve su variante `fdroid`, sin el actualizador integrado), así
que una app instalada desde GitHub u Obtainium se actualiza desde aquí sin
reinstalar. La llave del repositorio solo firma el índice; cada app conserva
la suya.

También se publican betas, en el canal Beta: el cliente solo las ofrece si
activas las actualizaciones inestables o beta.

## Qué hay en este repositorio

- `config.yml`: configuración de fdroidserver. Sin secretos.
- `apps.tsv`: las apps, su repositorio de GitHub y el certificado con el que
  se firma cada release. Un APK que no coincida se rechaza.
- `metadata/`: categorías, licencia, enlaces y, para las apps que no traen
  metadatos de fastlane propios, resumen, descripción, icono y capturas. Los
  textos van en `<paquete>/<locale>/summary.txt` y `full_description.txt`
  (no en el `.yml`: fdroidserver ignora las traducciones si el `.yml` tiene
  Summary o Description), las capturas en
  `<paquete>/<locale>/images/phoneScreenshots/` y las novedades de la tienda en
  `<paquete>/<locale>/changelogs/<versionCode>.txt`.
- `publish.sh`: añade APK, regenera el índice y lo sube.
- `tools/vd2png.py`: convierte el icono adaptativo de una app en el PNG que
  se usa aquí como icono.
- `icon.png`, `icon.svg`: el icono del repositorio.

## Publicar una release

Después de la release de la app en GitHub, escribe sus novedades en
`metadata/<paquete>/{en-US,es-ES}/changelogs/<versionCode>.txt` (unas pocas
líneas cortas, menos de 500 caracteres) y luego:

```sh
uv tool install fdroidserver          # una vez
./publish.sh github gnacho/ocnews-android
./publish.sh deploy
```

Allo y revela se añaden desde su build `fdroid`, con sus textos, capturas y changelogs de
tienda. Su release de GitHub lleva la variante `github`, con el actualizador
interno, así que `./publish.sh github gnacho/allo` se niega (columna `add` de
`apps.tsv`):

```sh
./publish.sh add path/to/composeApp-fdroid-release.apk \
    --fastlane path/to/allo/fastlane/metadata/android
./publish.sh deploy
```

### Betas

Una release cuyo versionName lleve `-alpha`, `-beta` o `-rc` (por ejemplo
`0.2.6-beta1`) se publica igual, con su propio versionCode más alto. La
versión recomendada sigue siendo la última estable: todo lo que va por encima
entra en el canal Beta, que el cliente solo ofrece a quien activa las
actualizaciones inestables o beta en sus ajustes. La siguiente estable necesita
un versionCode mayor que el de la beta. Una beta no se adjunta a una release de
GitHub: una app con actualizador integrado se la ofrecería a todo el mundo.

El directorio de trabajo con todos los APK que se sirven es
`~/.local/share/cloudless-fdroid` (`CLOUDLESS_FDROID_STATE`). El keystore del
repositorio y sus contraseñas están fuera de git: por defecto
`~/.android-keys/cloudless-fdroid-repo.jks` y
`~/.android-keys/cloudless-fdroid-repo.secrets`. Perder esa llave obliga a
cada usuario a quitar el repositorio y volver a añadirlo con una huella
nueva.

## Añadir una app

Añade una línea a `apps.tsv` con su paquete, su repositorio de GitHub y el
SHA-256 de su certificado de firma (`apksigner verify --print-certs`), un
`metadata/<paquete>.yml` y un icono en
`metadata/<paquete>/en-US/images/icon.png` si la app no trae metadatos de
fastlane (`tools/vd2png.py <app>/src/main/res <png>`). Después,
`./publish.sh github ...`.

## Dónde se sirve

En el CT 2111 de nodo2, `/opt/cloudless-fdroid`, a través del bloque
`fdroid.cloudless.club` de su Caddyfile. `deploy` descomprime lo subido junto
a la copia en servicio y las intercambia, así que un cliente nunca lee un
índice que nombre un APK que aún no se ha subido.

## Licencia

[AGPL-3.0-or-later](LICENSE). Las apps mantienen sus propias licencias.
