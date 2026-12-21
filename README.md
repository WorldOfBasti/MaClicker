# MaClicker
MaClicker is a simple auto clicker for your Mac. It was built with Swift and requires macOS 12 Monterey or later. It is possible to achieve up to 100 clicks per second.
<br>
![](images/program.png)
<br>
Two languages are currently supported:
- English
- German

## Usage

### Installation
[Download MaClicker.dmg](https://github.com/WorldOfBasti/MaClicker/releases/latest/download/MaClicker.dmg), open it and drag MaClicker to Applications. Open MaClicker from Applications and follow the setup window to allow automatic clicks in other apps.

| macOS | Where to allow MaClicker |
| --- | --- |
| 27.3 and later | System Settings → Privacy & Security → System & App Protection Override |
| 27.0–27.2 | System Settings → Privacy & Security → Device Control and Data Access |
| 13–26 | System Settings → Privacy & Security → Accessibility |
| 12 | System Preferences → Security & Privacy → Privacy → Accessibility |

If MaClicker is missing, click **+** to add it. On macOS 27.3 and later, **Choose Apps** limits access to the apps you select. Some shortcuts or clicks may be blocked. **Override System Protections** grants full control of your Mac. [Review what this allows](https://support.apple.com/en-us/149699) before confirming.

To finish setup later, click the MaClicker menu bar icon and choose **Allow Clicks…** or **Limited Access…**.

### Select mode
Currently, you can choose between three modes:
- Toggle <br>
This mode enables or disables the auto clicker when the activation key is pressed.
- Hold <br>
This mode enables the auto clicker while the activation key is held.
- Lock <br>
This mode simply holds the selected mouse button (enable/disable with activation key).

### Select activation key
Click Select and press a key on its own or with ⌃ Control, ⌥ Option, ⇧ Shift or ⌘ Command. For example, hold ⌘ and press K to set ⌘K. Press Esc to cancel.

Use the exact shortcut to activate the clicker. In Hold mode, releasing the key or any required modifier stops clicking.

### Select mouse button
Currently, you can choose between two mouse buttons to use:
- Left mouse button
- Right mouse button <br>

### Select clicks per second (click speed)
Choose a speed from 1 to 100 clicks per second.

Enable **Show clicks per second in menu bar** to see the average since clicking started in Toggle or Hold mode. The number disappears when clicking stops.

### Select click limit
You can enable and set a click limit. The auto clicker stops when the limit got reached.

## Building
If you want to build MaClicker from source, follow these steps:
- Download the source code
- Open the project with xCode
- Build the project

For maintainers, see [Preparing a GitHub release](release/README.md).

## Acknowledgements
- The [Sauce project](https://github.com/Clipy/Sauce), it helps me using keyCodes with different keyboard layouts.
- The [Sparkle project](https://sparkle-project.org), for the update process

## Want to support this project?
The best way to support this project is to create issues and sending pull requests. Alternatively, you can translate the program to [other languages](src/MaClicker/Resources/).
