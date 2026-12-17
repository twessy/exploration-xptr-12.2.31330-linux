# Midnight 12.2 xPTR local exploration prototype

Text/source-only research package for the **12.2.0.71330 xPTR** World of Warcraft client and a pinned TrinityCore revision. The verified local flow reaches character select, enters the world, supports exploration GM commands, and renders the tested destinations listed below.

This is a build-specific prototype for an **offline loopback sandbox**. It is not a complete Midnight emulator.

## Included

- TrinityCore source patch against `633af188abd846473abe08ed4180aa2dde964d3e`.
- Minimal local-launcher patch against `dd1df496ee646d6a2033790917ef70685313a2a2`.
- Verified opcode mappings and 12.2 packet/update-field changes.
- One-attempt offline launch, login, realm selection, and Enter World helpers.
- Synthetic `sandbox@local` account setup and a generic Explorer character seed.
- Named exploration teleports and a chat-command helper.
- Central path configuration in `config/paths.conf`.

The package contains no client installation, extracted DB2/maps/vmaps, world or hotfix records, client dumps, packet captures, screenshots, crash reports, compiled binaries, database dumps, certificates, or reverse-engineering/dumper tools. The launcher patch excludes the experimental opcode/page-reading code used during research.

## Validation performed

- The pinned core builds `worldserver` and `bnetserver` successfully; both patches pass clean-apply checks.
- Shell and Python syntax checks pass. The Explorer seed was executed in a transaction and rolled back successfully.
- A live local client completed EEM, received its one-character enum, entered map 3062, created the active player, disabled the loading screen, and had `.gm on` accepted in the worldserver GM log.
- The test installation required a private `.build.info` overlay because its active xPTR entry had been removed by a later metadata update. The real install file was not modified.
- Validation resumed the same client after setup corrections. The sanitized launcher patch was not recompiled on the validation host because the .NET SDK was unavailable; a fresh seeded database was not boot-tested as a new character.

## External requirements

You must supply these locally from your own installation and normal TrinityCore setup:

1. Linux with user/network namespaces, Wine, X11, `xdotool`, `xclip`, MariaDB, Python 3, Git, CMake, Ninja, a C++ compiler, OpenSSL, and hardware Vulkan/RADV.
2. A fully installed **12.2.0.71330 xPTR** client, including all content needed for the maps you intend to visit, or permission for the anonymous host-side CDN helper to cache missing public files. The client itself has no external network route and uses hardware DX12.
3. Server-ready `dbc/`, `maps/`, `vmaps/`, and `gt/` extracted from that client. Do not commit these files.
4. Initialized auth, characters, world, and hotfixes databases matching the pinned core, with the required 12.2 hotfix data. Follow the normal TrinityCore database installation procedure. Only schema changes and the synthetic Explorer seed are included here.
5. A local custom-server launcher executable that Wine can run. Use an existing local build, or build the patched Arctium launcher on Linux with the .NET 8 SDK where that target is supported. Store the executable outside Git or under ignored `.work/`.

The client talks only to loopback. By default, an in-namespace CDN mirror serves cached public content; on a miss, a host-side helper fetches anonymous public CDN files with a generic user agent. It handles no account, login, or identity data. Cache files stay under ignored `.work/`. Set `ENABLE_CDN_MIRROR=0` in `config/local.conf` for a fully preinstalled client with no host-side fetching.

## Setup

Run commands from this directory.

1. Prepare pinned sources and apply the patches:

   ```bash
   bash scripts/prepare.sh
   bash scripts/build.sh
   ```

   On a Linux system with the .NET 8 SDK, you can also request the launcher build:

   ```bash
   BUILD_LAUNCHER=1 bash scripts/build.sh
   ```

   If that target is unsupported by the local .NET installation, set `LAUNCHER_EXE` to an existing locally built launcher. This optional launcher build path was not validated on the current host.

2. Create `config/local.conf` (already ignored by Git) from the supplied example, then replace its example paths:

   ```bash
   cp config/local.conf.example config/local.conf
   ```

   The main settings are:

   ```bash
   WOW_ROOT="/path/to/World of Warcraft"
   WOW_PRODUCT="_xptr_"
   WOW_BINARY="WowT.exe"
   GAME_DATA_DIR="/path/to/server-data"
   LAUNCHER_EXE="/path/to/Arctium WoW Launcher.exe"
   ```

   `GAME_DATA_DIR` must directly contain `dbc`, `maps`, `vmaps`, and `gt`. The other defaults place downloaded sources, builds, databases, Wine state, generated configuration, and logs under `.work/`.

   Existing builds can be reused by setting `TC_SOURCE_DIR`, `TC_BUILD_DIR`, `BIN_DIR`, and the MariaDB tool paths in `config/local.conf`. The standard Aurora test certificate and key supplied by the pinned TrinityCore source are used automatically; `BNET_CERT_FILE` and `BNET_KEY_FILE` can override them. Do not commit local configuration or private keys.

   If a desktop launcher removed the active xPTR entry from `.build.info`, restore it through your own installation. Alternatively, set `BUILD_INFO_OVERLAY` to your own repaired copy; the sandbox bind-mounts that copy only inside its private mount namespace and never changes the real file. No build metadata is included in this package.

3. In the client's external WTF configuration, set the login portal to loopback:

   ```text
   SET portal "127.0.0.1"
   ```

4. Generate local server configuration and link the external data directories:

   ```bash
   bash scripts/configure.sh
   ```

5. Start **one** boot:

   ```bash
   bash scripts/start.sh
   ```

   The script applies the local build/realm settings, starts MariaDB if necessary, starts the servers and client in a private network namespace, submits the synthetic login, configures the local EEM trust exchange, selects the local realm, and clicks Enter World.

   There are no automatic retries. If startup stalls, do not launch another client. Inspect `.work/logs/` and the running PIDs first. If the client and servers are still alive after an interrupted login helper, resume that same boot with `bash scripts/finish_login.sh CLIENT_PID`. Use `bash scripts/stop.sh` to stop the client and servers; MariaDB remains warm.

## Exploration commands

Send a command through the focused game window:

```bash
bash scripts/chat.sh '.gm on'
bash scripts/chat.sh '.gm fly on'
bash scripts/chat.sh '.cheat god on'
bash scripts/chat.sh '.modify speed fly 5'
bash scripts/chat.sh '.modify speed swim 5'
bash scripts/chat.sh '.modify speed walk 3'
```

Restore a speed with rate `1`, for example `.modify speed fly 1`.

Verified destinations:

```text
.tele midnight_grid_24_33_3232       Founder's Point, map 3232
.tele midnight_worldcore_43_29_3051  The Worldcore, map 3051
.go xyz 1450 1850 200 2548           Emerald Dream, map 2548
.save                                Save the current character
```

Use map **2548** for this Emerald Dream destination. Legacy map **169** reaches a terrain-renderer layer-count assertion in this client.

The world console helper accepts a single command:

```bash
bash scripts/console.sh 'reload game_tele'
```

## Current boundaries

- The RPE reason correction, active-player iterator flag, and self-only object filtering remain temporary compatibility diagnostics. They are enabled in the tested launch path.
- Normal character creation is unfinished; the Explorer seed is provided for exploration.
- Only the ported packet/update-field subset is expected to work. Unmapped gameplay, combat, quests, groups, auctions, and other systems may be absent or may assert.
- Opcode values and native state offsets are specific to build 71330.
- Keep the realm bound to loopback and the client inside the offline namespace. `Sandbox.SkipClientProof=1` is only for this isolated setup.
- Use one serialized client boot. Do not run parallel or rapid repeated boots on the affected GPU setup.


## Layout

```text
config/    Paths, verified opcode mappings
patches/   Pinned TrinityCore and minimal local-launcher source patches
scripts/   Build, configuration, serialized sandbox, and chat helpers
sql/       Schema update, loopback build settings, synthetic Explorer seed
.work/     Ignored local sources, builds, generated configuration, and state
```

## Licensing

The TrinityCore-derived patch and accompanying scripts are distributed under GNU GPL version 2 or later; see `LICENSE`. TrinityCore retains its own copyright and license in the pinned upstream source. The launcher patch is for the separately licensed Arctium project; its license is reproduced in `LICENSE-ARCTIUM`. All other external projects and game content retain their respective terms.
