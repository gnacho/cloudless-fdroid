# cloudless.club F-Droid repository

<p align="center">
  <a href="README.md">English</a> |
  <a href="README.es.md">Español</a>
</p>

The F-Droid repository of the cloudless.club Android apps, built and signed by
their developer:

| App | Source |
|-----|--------|
| Allo, a personal CRM | [gnacho/allo](https://github.com/gnacho/allo) |
| CameraRoll, photo gallery that backs up to Nextcloud or OpenCloud | [gnacho/cameraroll](https://github.com/gnacho/cameraroll) |
| Kotlin Gallery, local gallery and photo editor | [gnacho/gallery](https://github.com/gnacho/gallery) |
| ocnews, RSS reader for OpenCloud and Nextcloud News | [gnacho/ocnews-android](https://github.com/gnacho/ocnews-android) |
| ocnotes, notes for OpenCloud and Nextcloud Notes | [gnacho/ocnotes-android](https://github.com/gnacho/ocnotes-android) |
| ocphotos, photos for OpenCloud | [gnacho/ocphotos-android](https://github.com/gnacho/ocphotos-android) |
| ocphotos dev, test builds of ocphotos (can break) | [gnacho/ocphotos-android](https://github.com/gnacho/ocphotos-android) |
| revela, offline photo editor in the style of Snapseed | [gnacho/revela](https://github.com/gnacho/revela) |

## Add it to your F-Droid client

In F-Droid, Droid-ify or Neo Store, add the repository

```
https://fdroid.cloudless.club/repo
```

with the fingerprint

```
A48781F4D34B36BD22F64093BEFD5AA184047E42388758EFD7167FD224176F4A
```

or, on the phone, open
[this link](fdroidrepos://fdroid.cloudless.club/repo?fingerprint=A48781F4D34B36BD22F64093BEFD5AA184047E42388758EFD7167FD224176F4A).
[fdroid.cloudless.club](https://fdroid.cloudless.club) has a QR code of it.

Every app is the same APK as its GitHub release, signed with the same key
(Allo and revela serve their `fdroid` flavour, without the in-app updater), so an app
installed from GitHub or Obtainium is updated from here without reinstalling.
The repository key only signs the index; each app keeps its own key.

Betas are published too, in the Beta release channel: the client only offers
them if you turn on unstable or beta updates.

## What is in this repository

- `config.yml`: fdroidserver configuration. No secrets.
- `apps.tsv`: the apps, their GitHub repository and the certificate every
  release of each is signed with. An APK that does not match is refused.
- `metadata/`: categories, licence, links and, for apps that have no fastlane
  metadata of their own, summary, description, icon and screenshots. Texts
  go in `<package>/<locale>/summary.txt` and `full_description.txt` (not in
  the `.yml`: fdroidserver ignores the translations when the `.yml` has a
  Summary or Description), screenshots in
  `<package>/<locale>/images/phoneScreenshots/`, and the store's What's new
  in `<package>/<locale>/changelogs/<versionCode>.txt`.
- `publish.sh`: adds APKs, regenerates the index and uploads it.
- `tools/vd2png.py`: renders an app's adaptive launcher icon to the PNG used
  as its icon here.
- `icon.png`, `icon.svg`: the repository icon.

## Publishing a release

After the GitHub release of the app, write its What's new in
`metadata/<package>/{en-US,es-ES}/changelogs/<versionCode>.txt` (a few short
lines, under 500 characters), then:

```sh
uv tool install fdroidserver          # once
./publish.sh github gnacho/ocnews-android
./publish.sh deploy
```

Allo and revela are added from their `fdroid` build, with their store texts,
screenshots and changelogs. Their GitHub release carries the `github` flavour, with the in-app
updater, so `./publish.sh github gnacho/allo` refuses (the `add` column of
`apps.tsv`):

```sh
./publish.sh add path/to/composeApp-fdroid-release.apk \
    --fastlane path/to/allo/fastlane/metadata/android
./publish.sh deploy
```

### Betas

A release whose versionName contains `-alpha`, `-beta` or `-rc` (for example
`0.2.6-beta1`) is published the same way, with its own higher versionCode. The
recommended version stays on the newest stable release: everything above it
goes to the Beta release channel, which the client only offers to users who
turn on unstable or beta updates in its settings. The next stable release
needs a versionCode above the beta's. A beta is not attached to a GitHub
release: an app with an in-app updater would offer it to everyone.

The working directory with every APK served is `~/.local/share/cloudless-fdroid`
(`CLOUDLESS_FDROID_STATE`). The repository keystore and its passwords are kept
outside git: `~/.android-keys/cloudless-fdroid-repo.jks` and
`~/.android-keys/cloudless-fdroid-repo.secrets` by default. Losing that key
means every user has to remove the repository and add it again with a new
fingerprint.

## Adding an app

Add a line to `apps.tsv` with its package, GitHub repository and the SHA-256
of its signing certificate (`apksigner verify --print-certs`), a
`metadata/<package>.yml`, and an icon at
`metadata/<package>/en-US/images/icon.png` if the app has no fastlane metadata
(`tools/vd2png.py <app>/src/main/res <png>`). Then `./publish.sh github ...`.

## Where it is served

CT 2111 on nodo2, `/opt/cloudless-fdroid`, through the `fdroid.cloudless.club`
block of its Caddyfile. `deploy` unpacks the upload next to the live copy and
swaps it in, so a client never reads an index that names an APK not uploaded
yet.

## License

[AGPL-3.0-or-later](LICENSE). The apps keep their own licences.
