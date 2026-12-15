# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project

LexKey (a fork of OpenKey, bundle id `vn.hana.lexkey`) is an open-source (GPL) Vietnamese input method for macOS and Windows (Linux is a stub). Source files, classes and the Xcode target/scheme still use the OpenKey name; only user-facing text, the product/executable name (`LexKey.app`, `LexKey64.exe`/`LexKey32.exe`), the bundle id and the Windows registry key (`HKCU\SOFTWARE\Hana\LexKey`) were renamed. Both apps copy the old OpenKey settings over on first run. Instead of the OS "preedit" mechanism (which causes the underline issue on macOS), it intercepts key events globally and rewrites typed text by sending **backspaces followed by replacement characters**. Only Telex input and the Unicode (precomposed) code table are supported — VNI / Simple Telex and the TCVN3 / VNI-Windows / Unicode compound / CP1258 tables were removed, so the engine has no `vInputType` / `vCodeTable` settings; the Convert Tool only changes case / removes marks on Unicode text. The UI must say plainly that only Telex and Unicode are supported. Docs and UI strings are largely in Vietnamese.

## Build

There is no test suite and no linter; verification is by building and typing in a real app.

macOS (Xcode; only one real target, `OpenKey` — the `OpenKeyHelper` scheme has no matching target in the project):

```bash
xcodebuild -project Sources/OpenKey/macOS/OpenKey.xcodeproj -scheme OpenKey -configuration Debug build
```

Release builds are made via Xcode Product → Archive (see the build section of `README.md`). If the build fails with `invalid in C99` in `MJAccessibilityUtils.m`, add `extern BOOL AXAPIEnabled();` at the top of that file. The app needs Accessibility permission (System Settings → Privacy & Security → Accessibility) to receive key events; rebuilt binaries often need the permission re-granted.

Windows (Visual Studio / MSBuild, as in `.github/workflows/msbuild.yml`, which is the only CI):

```
msbuild -m -target:Rebuild -p:Configuration=Release -p:Platform=x64 .\Sources\OpenKey\win32\OpenKey
```

## Architecture

```
Sources/OpenKey/
  engine/      platform-independent C++ typing engine (shared by all platforms)
  macOS/       Objective-C/Objective-C++ app (ModernKey/ = main app sources)
  win32/       Win32 C++ app (OpenKey.sln: OpenKey)
  linux/       placeholder only
```

### Engine (`engine/`)

- **Entry point** is `vKeyHandleEvent()` in `Engine.cpp`. The platform layer calls it for every key-down and mouse event; the engine mutates internal state (the current word in `TypingWord[]`) and fills a single `vKeyHookState` struct (pointer obtained once from `vKeyInit()`).
- **Output contract** (`vKeyHookState` in `DataType.h`): `code` (`vDoNothing`, `vWillProcess`, `vBreakWord`, `vRestore`, `vReplaceMaro`, `vRestoreAndStartNewSession`), `backspaceCount`, `newCharCount`, `charData[]`, plus `macroKey`/`macroData` for macro expansion. The platform layer reads this and synthesizes the backspaces and new characters. Changes to engine semantics must be mirrored in **both** `macOS/ModernKey/OpenKey.mm` and `win32/OpenKey/OpenKey/OpenKey.cpp`.
- **Configuration is global `extern int` variables** declared in `Engine.h` (`vLanguage`, `vCheckSpelling`, `vQuickTelex`, …) and **defined by each platform app**, not by the engine. Adding a setting means: declare in `Engine.h`, define + load/save in each platform, and add UI on each platform.
- **Key codes are platform-specific**: `DataType.h` includes `platforms/mac.h`, `win32.h` or `linux.h` (by `LINUX` / `_WIN32` macros) which define `KEY_A`, `KEY_DELETE`, etc. as native virtual key codes. The engine only uses these `KEY_*` names, never raw numbers.
- **Character encoding inside the engine**: each typed char is a `Uint32` with the key code in the low 16 bits and flag bits for caps, tone (â/ê/ô), tone-w (ă/ơ/ư), the five marks, standalone, and char-code (see masks in `DataType.h`). `getCharacterCode()` converts to the Unicode output character using `_codeTable` in `Vietnamese.cpp`.
- Other engine modules: `Macro.cpp` (text-expansion map, serialized to bytes), `SmartSwitchKey.cpp` (per-app remembered language, serialized to bytes), `ConvertTool.cpp` (change case / remove marks of Unicode text, used by the Convert Tool UI and hotkey).

### macOS app (`macOS/ModernKey/`)

- `OpenKey.mm` is the core glue: installs a `CGEventTap`, loads settings from `NSUserDefaults` (`LOAD_DATA` macro), calls `vKeyHandleEvent`, and posts synthetic events (`SendBackspace`, `SendNewCharString`) via `CGEventTapPostEvent`. Also handles app-switch for smart switch and many per-app workarounds (browsers, Spotlight, autocorrect fix).
- `AppDelegate.m` owns the status-bar menu (template icon drawn by `OKMenuBarIcon`) and app lifecycle. All UI windows were merged into one settings window built in code with Auto Layout (no storyboard scenes): `OKSettingsWindowController.mm` (toolbar tabs Bộ gõ / Gõ tắt / Chuyển mã / Hệ thống, including the macro table editor) on top of the small component kit in `OKUI.h/.m` (grouped rows, bound switches, `OKShortcutField` hotkey recorder). `Main.storyboard` now only holds the application scene (main menu + AppDelegate). `OpenKeyManager.m` starts/stops the event tap, runs quick convert, and checks for new versions; `MJAccessibilityUtils.m` checks Accessibility permission. Macro and smart-switch data are stored in `NSUserDefaults` as binary blobs produced by the engine.
- Debug builds can render every settings tab (light + dark) and the menu bar icons to PNG without Accessibility permission: `LexKey.app/Contents/MacOS/LexKey -OKSnapshotDir /some/dir`.
- App icon: `Assets.xcassets/AppIcon.appiconset`, generated by `swift tools/make_app_icon.swift` (run from `Sources/OpenKey/macOS`). Minimum macOS is 12.0.
- `OpenKeyHelper/` is a login-item helper app.

### Windows app (`win32/OpenKey/`)

- `OpenKey.cpp` is the counterpart of `OpenKey.mm`: low-level keyboard/mouse hooks, calls the engine, sends input. Settings persist in the registry (`OpenKeyHelper.cpp`). Dialogs (`MainControlDialog`, `MacroDialog`, `ConvertToolDialog`) derive from `BaseDialog`; tray icon in `SystemTrayHelper.cpp`. Can restart itself as Administrator (opt-in "Chạy với quyền Admin" setting, off by default) to type in games.

### Versioning

Neither app has an About screen or checks for updates (the About tab, the update checker, `OpenKeyUpdate` and `version.json` were removed). Release notes go in `CHANGELOG.md`.
