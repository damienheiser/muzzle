<img src="assets/logo.svg" alt="" width="88" height="88">

# Muzzle

Muzzle is a macOS firewall and network monitor for macOS 15 and later. It is a prototype: the app has most of its screens, but it does not build with Xcode 27.2 at the moment.

The [project site](https://muzzle.arf.io) describes the planned product.

## What is here

| Folder | Contents |
| --- | --- |
| `swift/` | The SwiftUI app. It manages packet filter (PF) and application firewall (ALF) rules, location profiles and VPNs, and shows connections and traffic. |
| `src/mfwa/` | Python code for traffic inspection, ad blocking and logging. It needs Python 3.12. The `mfwa status` and `mfwa backup` commands are not written yet. |
| `outcomes/` | Preset firewall and network changes, in YAML. |
| `services/` | Descriptions of Apple services and the hosts they contact. |
| `extensions/` | Chrome and Firefox extensions for the ad blocker. |
| `runbooks/` | Steps for changing firewall rules and for locking a machine down. |

## Build the app

```sh
cd swift
swift build
```

## Licence

No licence has been chosen yet.
