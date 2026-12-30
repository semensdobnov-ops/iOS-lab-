# iOS Lab Version Spoofer — Stage 1

Experimental rootless Theos tweak plus an iOS Lab companion screen.

## What it does

When a compatible jailbreak injector loads the tweak and the exported profile is enabled, it hooks:

- `-[UIDevice systemVersion]`
- `-[NSProcessInfo operatingSystemVersion]`
- MobileGestalt `MGCopyAnswer("ProductVersion")`

The default state is **disabled**. The tweak does not edit `SystemVersion.plist`, the sealed system volume, firmware, or build number.

This is not a guarantee that every app or Apple's server-side checks will report the spoofed version. Apps may use other APIs, build identifiers, kernel interfaces, or remote verification.

## Companion profile

The iOS Lab app exports an XML property list with:

- `Enabled`: boolean
- `ProductVersion`: e.g. `18.0`
- `Mode`: `SystemWide`
- `SchemaVersion`: 1

Expected preferences path after a compatible jailbreak is available:

`/var/mobile/Library/Preferences/com.ioslab.versionspoofer.plist`

The companion IPA cannot write to this protected preferences path by itself. Copy the exported profile there using an appropriate jailbreak file manager, then restart affected processes.

## Build

GitHub Actions → **Build iOS Lab Version Spoofer** → **Run workflow**.

The workflow uploads:
- an unsigned iOS Lab IPA (companion UI);
- a rootless `.deb` tweak package.

The IPA needs normal sideload signing. The `.deb` is not an IPA and is installed only through a compatible jailbreak package manager.

## Device limitation

The target iPhone SE (2nd generation, iPhone12,8) on iOS 18.7.8 currently has no confirmed compatible jailbreak path in the iOS Guide compatibility table. Building the package does not make it installable on a non-jailbroken phone. Do not install random bootstrap or exploit payloads to force it.
