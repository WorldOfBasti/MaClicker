# Release MaClicker

Run `brew install create-dmg` once.

1. Bump the version and build in Xcode. Export `MaClicker.app` with Developer ID.
2. Write `release/notes/<version>.html`.
3. Run from the repo root with your `notarytool` profile.
   ```sh
   ./release/prepare.sh --notarize "PROFILE" /path/to/MaClicker.app
   ```
   For a local preview, omit `--notarize "PROFILE"`.
4. Commit `release/appcast.xml`. Create a [GitHub release](https://github.com/WorldOfBasti/MaClicker/releases/new) tagged `<version>` (e.g. `1.3.0`).
5. Attach `MaClicker.dmg` and `appcast.xml` from `build/releases/<version>/`. Publish as **Latest**.
