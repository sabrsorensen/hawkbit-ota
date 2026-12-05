# hawkbit-ota

A proof of concept for safe over-the-air (OTA) updates on a Raspberry Pi 4.

- [Eclipse hawkBit](https://eclipse.dev/hawkbit/) hosts the updates and tracks which device runs what.
- [SWUpdate](https://swupdate.org/) on the Pi downloads and installs updates from hawkBit.
- [U-Boot](https://u-boot-project.org/) boots one of two system copies (A/B) and switches back automatically if an update won't boot.
- [Buildroot](https://buildroot.org/) builds the whole system image.

The Pi serves a small web page saying which image it runs ("Hello from Ford, version 1.0.1"), so you can see an update land.

## How an update works

The SD card has two system partitions, A and B. The Pi runs from one while updates are written to the other.

```mermaid
sequenceDiagram
    participant H as hawkBit
    participant S as SWUpdate (on the Pi)
    participant U as U-Boot
    S->>H: Any update for me? (every 20 s)
    H-->>S: Yes: Ford 1.0.1
    S->>S: Write it to the unused slot
    S->>U: Boot the new slot next, and count boots
    S->>S: Reboot
    U->>U: Boot the new slot
    Note over S: Health check passes:<br/>commit and stop counting
    S->>H: Update succeeded
```

If the new system doesn't pass its health check, it reboots. After **3 failed boots**, U-Boot switches back to the old slot and SWUpdate tells hawkBit the update failed.

The settings that drive this live in the U-Boot environment (`/boot/uboot.env`):

| Variable | Meaning |
| --- | --- |
| `active_slot` | `a` or `b`: which slot to boot |
| `upgrade_available` | `1` while a new update is on trial: U-Boot counts boots |
| `bootcount` | Boots so far during the trial |
| `ustate` | SWUpdate's result: `1` installed, `2` passed, `3` failed |

## What's in this repo

This is a [Buildroot external tree](https://buildroot.org/downloads/manual/manual.html#outside-br-custom): only the changes, kept outside Buildroot itself.

| Path | What it does |
| --- | --- |
| `configs/rpi4_hawkbit_ota_defconfig` | Buildroot settings |
| `board/rpi4/uboot-ab-rollback.fragment` | U-Boot's A/B choice, boot counting and rollback |
| `board/rpi4/rootfs_overlay/etc/init.d/S95ab-health` | Health check that commits or rejects an update |
| `board/rpi4/rootfs_overlay/etc/swupdate/conf.d/` | SWUpdate startup fixes, each explained in its file |
| `board/rpi4/swupdate.cfg.in` | SWUpdate's hawkBit settings, filled in from `device.env` |
| `board/rpi4/post-build.sh` | Fills in settings and writes the demo page |
| `board/rpi4/post-image.sh`, `genimage.cfg.in` | Builds the SD card image with both slots |
| `board/rpi4/patches/uboot/` | Fixes a U-Boot hang on the Pi 4 serial port |
| `swu/` | Packs a system image into an update file (`.swu`) and sends it to hawkBit |
| `server/` | Docker Compose setup for hawkBit and a web UI |
| `build.sh` | Builds an image and its update file in one step |

## Quick start

You need a Raspberry Pi 4, an SD card of at least 32 GB, and a Linux machine to build on.

### 1. Start hawkBit

```sh
cd server
cp .env.example .env   # choose passwords
docker compose up -d
```

Open the UI on port 8084 and sign in as `admin`. Create a target (your device), for example `rpi4-demo`, and copy its security token.

### 2. Configure the device

```sh
cp device.env.example device.env
```

Set the hawkBit address, the device name and the token you copied. `device.env` stays out of Git.

### 3. Build and flash the first image

On NixOS, or with Nix installed, run builds inside the included environment:

```sh
nix run . -- ./build.sh Zaphod 1.0.0
```

Elsewhere, install [Buildroot's requirements](https://buildroot.org/downloads/manual/manual.html#requirement) and run `./build.sh Zaphod 1.0.0`. The first build can take an hour or more.

Write the image to the SD card, replacing `/dev/sdX` with your card:

```sh
sudo bmaptool copy output/images/sdcard.img /dev/sdX
```

The Pi boots, gets an address over Ethernet and starts asking hawkBit for updates.

### 4. Send an update

```sh
nix run . -- ./build.sh Ford 1.0.1
```

This makes `out/ford-1.0.1.swu`. Send it to the Pi:

```sh
./swu/deploy.sh out/ford-1.0.1.swu Ford 1.0.1
```

The script asks for the hawkBit admin password, uploads the file and assigns it to your device. It needs `curl` and `jq`. You can also do the same by hand in the hawkBit UI: upload the file as a software module, add it to a distribution set and assign that to your device.

Within a minute the Pi installs the update, reboots and shows "Hello from Ford".

### 5. Test rollback

```sh
nix run . -- ./build.sh Trillian 1.0.2 --broken
```

This update has no demo page, so its health check fails. Send it the same way:

```sh
./swu/deploy.sh out/trillian-broken-1.0.2.swu Trillian 1.0.2
```
 The Pi reboots three times, returns to Ford, and hawkBit shows the update as failed.

## Limits

This is a learning project, not a product. Before using these ideas for real devices:

- **Updates aren't signed or encrypted**, and hawkBit is reached over plain HTTP. SWUpdate supports signed updates and HTTPS.
- **Every image shares one device identity.** A fleet needs a different name and token per device.
- **The health check is minimal.** It only checks for a network address and the demo page.
- **The U-Boot environment has one copy.** A power cut while it's being saved could corrupt it.
- **Each slot makes its own SSH host key** the first time it boots, so SSH warns that the key changed after every update or rollback.
- **Each slot is 10 GB**, so the card needs at least 32 GB.

## License

GPL-2.0-or-later, the same as Buildroot and U-Boot, which several files here are based on. See [COPYING](COPYING). `server/docker-compose.yml` is adapted from the [hawkBit project's examples](https://github.com/eclipse-hawkbit/hawkbit/tree/master/docker) (EPL-2.0).
