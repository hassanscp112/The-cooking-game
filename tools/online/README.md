# Playing with friends far away

A kitchen has three doors, open at the same time (`game/core/net.gd`, `doors.gd`, `far.gd`, `pals.gd`):

- **Same Wi-Fi**, as before. It opens at once and needs no internet.
- **Internet**, through Epic Online Services (free). A few seconds after Start the kitchen has a code of six digits.
  Friends type it, on PC or phone. Nobody needs an account: every device signs in by itself as a guest.
- **Steam**, PC only, while Steam is running. Nobody types anything: friends see the kitchen in their list, get an
  invitation on their slate, or press "Join game" in Steam. Everybody needs an own Steam account.

Godot sees one network with the host as number 1, so the kitchen doesn't know which way a friend came.
Without the add-on, the keys, the internet or Steam the other doors stay shut and everything else works.

## Before a build

    tools/online/get.sh                      # Epic's add-on (EOSG 3.1.0), the Windows engine with Steam in it, the keys
    godot --headless --path game --import    # twice: the first time may crash after its work is done

As long as there are no keys, Epic's add-on is left out: then Windows has only the two Steam files next to it, and the phone
is built the simple way, without Gradle.

None of it goes into the repository. The keys lie in the project's files, `build/epic-keys.cfg`:

    [epic]
    product_id=""
    sandbox_id=""
    deployment_id=""
    client_id=""
    client_secret=""

They come from Epic's Developer Portal (dev.epicgames.com/portal), product "The Cooking Game". The client there has the
policy "Peer2Peer", which allows signs (lobbies) and connections and nothing else. The keys end up inside the finished
game, as in every game with Epic's service, so that policy is what keeps them harmless.

The export says "Joining by code is in this build" and "Steam is in this build", or warns "NO CODES" and "NO STEAM".

**Windows:** five files now lie next to the exe and have to travel with it:

- `steam_api64.dll`. **Without it the exe does not start at all.**
- `steam_appid.txt`, with Valve's free test number 480 ("Spacewar"; Steam shows friends that name). A game that is on Steam
  has a number of its own (`APP` in `core/pals.gd`) and leaves this file out.
- `EOSSDK-Win64-Shipping.dll`, `libeosg.windows.template_debug.dev.x86_64.dll` (`…template_release.x86_64.dll` beside a release build), `xaudio2_9redist.dll`, for the code.

Steam comes as Godot 4.8 with GodotSteam 4.24 built in (from its makers' releases on GitHub), not as an add-on, so the
phone build has nothing of it. `get.sh` unpacks both kinds from the same archive: `online/steam/godot.exe` for `--export-release`,
`godot_debug.exe` for `--export-debug`. The PC version is the debug kind, see "What crashes the finished game" in `game/README.md`. `addons/online_parts/steam.gd` hands it to the Windows export; the preset stays as it is.
It has a class named `Steam`, so the game can't have one: the pots' steam is called `Wisps`.
GodotSteam is MIT; `steam_api64.dll` is Valve's, under the terms of the Steamworks SDK. To be settled before a release.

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

    tests/far_two.sh           # three players on a pretended internet that is late, shuffles and loses packets. `older`: somebody with another version knocks, and both sides are told

    tests/epic_real.sh         # three players over Epic's real service; needs the keys. Also `sleep`: one freezes and comes back, and `early`: one joins the moment the menu is there
    tests/steam_two.sh         # three players on a pretended Steam (tests/steam_stand_in.gd): together, cut, wrong

Steam itself can't be tried on one PC: two copies are the same account. It takes two PCs with two accounts that are friends.

Two copies on one computer are the same guest for Epic and can't join each other with the code. Use two devices, or give each
copy a home folder of its own as tests/epic_real.sh does.
