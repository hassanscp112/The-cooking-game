# Playing with friends far away

A kitchen has two doors, open at the same time (`game/core/net.gd`, `doors.gd`, `far.gd`):

- **Same Wi-Fi**, as before. It opens at once and needs no internet.
- **Internet**, through Epic Online Services (free). A few seconds after Start the kitchen has a code of six digits.
  Friends type it, on PC or phone. Nobody needs an account: every device signs in by itself as a guest.

Godot sees one network with the host as number 1, so the kitchen doesn't know which way a friend came.
Without the add-on, the keys or the internet the second door stays shut and everything else works.

## Before a build

    tools/online/get.sh                      # the add-on (EOSG 3.1.0, about 85 MB) and the keys
    godot --headless --path game --import    # twice: the first time may crash after its work is done

Neither goes into the repository. The keys lie in the project's files, `build/epic-keys.cfg`:

    [epic]
    product_id=""
    sandbox_id=""
    deployment_id=""
    client_id=""
    client_secret=""

They come from Epic's Developer Portal (dev.epicgames.com/portal), product "The Cooking Game". The client there has the
policy "Peer2Peer", which allows signs (lobbies) and connections and nothing else. The keys end up inside the finished
game, as in every game with Epic's service, so that policy is what keeps them harmless.

The export says "Online play is in this build", or warns "NO ONLINE PLAY in this build".

**Windows:** three files now lie next to the exe and have to travel with it: `EOSSDK-Win64-Shipping.dll`,
`libeosg.windows.template_release.x86_64.dll`, `xaudio2_9redist.dll`. Without them the game still runs, over Wi-Fi only.

**Android:** the add-on needs Godot's Gradle build and turns it on by itself. Once per machine:

- a JDK (17 or 21) and an Android SDK folder with `platforms/android-36`, `build-tools/36.1.0`, `build-tools/35.0.0`,
  `platform-tools` and an empty `cmdline-tools/latest`, both set in Godot's editor settings
  (`export/android/java_sdk_path`, `export/android/android_sdk_path`). The packages are zips on
  dl.google.com/android/repository, their names are in `repository2-3.xml` there.
- the first export with `--install-android-build-template` in front of `--export-release Android build/CookingHands.apk`.
  It makes `game/android/`, which stays out of the repository.
- If Maven Central answers 404 for things that exist, it is limiting the machine: use Google's copy of it,
  `https://maven-central.storage-download.googleapis.com/maven2/`, in `~/.gradle/init.gradle`.

Signing is the same as before. `fit.py` changes one place in the add-on, which doesn't know Godot 4.8's new template yet.

## Test

    tests/far_two.sh           # three players on a pretended internet that is late, shuffles and loses packets

Two copies on one computer are the same guest for Epic and can't join each other with the code. Use two devices.
