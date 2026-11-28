# ivms-view-keeper

PowerShell script for Windows that keeps the Hikvision iVMS-4200 live view in full screen and reloads grey or empty camera tiles by dragging the camera back onto them.

Unofficial; not affiliated with Hikvision.

**Status:** early. Built for a 1366x768 screen with a six-tile layout (1 large, 5 small). The tile reload has succeeded once in live use.

## What it does
Every 20 s, and only after 45 s without mouse or keyboard input:
- restores iVMS if minimized, or brings it to the front
- clicks the expand icon if iVMS is in a normal window
- if a tile stays grey or empty for 3 checks: leaves full screen, drags that tile's camera from the resource tree onto it, and expands again
- backs off when reloads keep failing (3, 3, 10, 10, 10, then 60 minutes)

It moves the real mouse. It does not detect frozen or black pictures.

## Setup
1. Put `ivms-view-keeper.ps1` in a folder of your choice. Its other files live in the same folder.
2. With iVMS in a normal window, save a screenshot crop of the title bar as `ivms-windowed-ref.png` in that folder: x=12, y=6, 110x28 pixels.
3. Adjust the screen positions for your resolution and layout: `$CX/$CY` (expand icon), `$TILES`, `1365/767` in `Move`, `1366,768` in `BadTiles`, the popup positions, the drag start x (150), `Park`, and the two tile colours.
4. Run it in the logged-in desktop session (it cannot work from a service or SSH):
   `powershell -ExecutionPolicy Bypass -File ivms-view-keeper.ps1`

Pause: create `ivms-keeper.disable` in the folder. Log: `ivms-view.log`.

See also: [broadcasting the screen](../streaming/README.md).
