# Inari

[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-ea4aaa?logo=githubsponsors&logoColor=white)](https://github.com/sponsors/ichikawacraice) [![Pix](https://img.shields.io/badge/Pix-QR%20code-32bcad?logo=pix&logoColor=white)](#support-inari)

A macOS app that shows Claude Code's notifications and permission requests in a black island pinned to the top of your screen, which grows from a small pill into a full board.

Works best with **[ichikawa-plugins](https://github.com/ichikawacraice/ichikawa-plugins)**, a Claude Code kit that adds orchestrated sessions and a panel of questions waiting for your answer, which Inari also lists in its **Perguntas** (Questions) tab.

The app's interface is in Brazilian Portuguese. Below, button and screen names are given in Portuguese with the translation in parentheses.

## What it does

A hook (`inari-hook`) talks to the app over a local socket, and a mascot, a little fox, lives in the island.

- **Cards for what needs you:** permission requests and questions you can answer right there, stopped sessions, failed turns, suggested sessions, and sessions that look stuck or looping.
- **Accounts and quota:** the 5-hour and weekly usage of the account in use, account switching, and resuming Claude app sessions that stopped on quota once it comes back.
- **GitHub:** mentions, review requests and activity on what you opened, read through the `gh` CLI.
- **Codex:** it also takes hooks from the Codex CLI.
- **Small comforts:** reminders to drink water and stretch, the music now playing, and a discreet mode while you share your screen.

Pressing **Criar sessão** (Create session), **Fazer aqui** (Do it here) and **Descartar** (Dismiss) in the Claude app from a suggested-session card needs the macOS Accessibility permission (asked once, or in **Ajustes** (Settings) → **Geral** (General)). Without it, the card only opens the session.

Contracts and socket format: [`docs/contratos.md`](docs/contratos.md) (in Portuguese).

## Install

Requires macOS 15 or later and a Swift 6 toolchain. Xcode itself is not needed. There is no prebuilt download: you build it from this repository.

1. Once per Mac: `scripts/criar-identidade.sh` (see **Code signing**). Without it the app is signed ad hoc and loses the Accessibility permission on every build.
2. `scripts/montar-app.sh` produces `build/Inari.app`, signed with the local identity if it exists.
3. Copy it to `/Applications` and open it.
4. Click the island at the top of the screen → gear → **Todas as configurações** (All settings) → **Geral** (General) → **Instalar hooks** (Install hooks). The screen lists the events before writing to `~/.claude/settings.json` and shows the backup path afterwards.
5. Start new Claude Code sessions: hooks are read when a session starts.

The install button is disabled outside an `.app` (for example with `swift run`), because the path written into the hook is that of the `inari-hook` inside the running `.app`. If you move the app, install the hooks again.

## Code signing

macOS ties the Accessibility permission to the app's signature. With ad hoc signing every build gets a new signature and the permission is lost. With a fixed local identity, later builds keep the same signing requirement and the permission stays.

- **Create (once):** run `scripts/criar-identidade.sh` in Terminal. It generates a self-signed certificate named "Inari Dev Local" (code signing only, 10 years), adds it to the login keychain and trusts it for code signing only; macOS asks for your password. Run the first build yourself, in Terminal: if macOS asks whether `codesign` may use the key, choose **Always Allow** (in a build run by an agent the dialog would just sit there).
- **Then:** run `scripts/montar-app.sh` and open the app. Remove the entries an ad hoc Inari left in Accessibility: turning on the switch of an old entry keeps the old signature, and macOS keeps refusing the new app.

  ```bash
  tccutil reset Accessibility dev.ichikawa.inari
  ```

  In System Settings › Privacy & Security › Accessibility, click **+**, pick `Inari.app` and turn it on. That is the last time.
- **Check:** `scripts/conferir-acessibilidade.sh [path to the .app]` prints `AXIsProcessTrusted=true|false` without closing the running Inari. With no path it checks `build/Inari.app`; the copy in `/Applications` only gives the same result if it was signed with the same identity.
- **Another name:** set `INARI_IDENTIDADE="My name"` for both scripts. `INARI_IDENTIDADE=- scripts/montar-app.sh` forces ad hoc signing.
- **Caution:** once the identity exists, any program running as your user can use `codesign` to sign code that macOS treats as Inari and that already has Accessibility. That is acceptable on a personal Mac; do not create it on a shared machine.
- **Undo:** the trust setting is stored separately from the certificate, so remove both:

  ```bash
  security find-certificate -c "Inari Dev Local" -p > /tmp/inari-dev-local.pem
  security remove-trusted-cert /tmp/inari-dev-local.pem
  security delete-identity -c "Inari Dev Local"
  ```

  `montar-app.sh` goes back to ad hoc.

## Uninstall

1. In **Todas as configurações** (All settings) → **Geral** (General), click **Remover hooks** (Remove hooks). It removes only Inari's entries and makes a backup first.
2. If it was on, turn off **Abrir ao ligar o Mac** (Open at login).
3. Quit Inari and delete `/Applications/Inari.app` and, if you like, `~/Library/Application Support/Inari/`.

The `~/.claude/settings.json.bak-inari-*` backups stay; delete them whenever you want.

## The island

- There is no menu bar icon: the pill at the top (on the notch, on MacBooks that have one) plays that role. Click it to open; **Recolher** (Collapse), Esc or a click outside closes it.
- Closed, the pill shows the title of the top card (the one Enter acts on, e.g. "Permitir Bash · inari", Allow Bash), the number of notifications and the highest quota of the account in use, 5-hour or weekly (orange ring; red from 90%; grey when the reading is more than 10 minutes old; the tooltip says which window). With a notch, the title sits to its right; the pill widens up to 640 pt and truncates the rest with "…". The orange dot pulses when a new notification arrives. **Mostrar cota na barra** (Show quota in the bar) turns the quota off.
- An unanswered permission request or question does not disappear: after 115 s Inari releases the hook (the Claude app's own prompt takes over) and the card stays as **Esperando você no app do Claude** (Waiting for you in the Claude app), with **Abrir sessão** (Open session) and **Dispensar** (Dismiss), until the request is decided in the app.
- Tabs include **Precisa de você** (Needs you: reminders and notifications), **Contas** (Accounts) and **Ajustes** (Settings, the most used ones), plus **Perguntas** (Questions) when ichikawa-plugins is installed and **Música** (Music) while something is playing.
- **Agendados** (Scheduled) tab: schedule a request for a session, or for a new session in a folder, at a set time or when the quota renews. If the Mac was asleep, it is sent when it wakes.
- **Compacto** (Compact) and **Normal** sizes. Screen: the one with the notch, a screen by name, the one under the mouse or the main one. If the chosen screen is disconnected the island moves to the main one, and returns when the screen comes back.
- **Water** and **stretch** reminders: set interval, hours and days in **Todas as configurações** (All settings) → **Lembretes** (Reminders). **Bebi** (I drank) and **Alonguei** (I stretched) reset the timer; **Adiar 10 min** (Snooze 10 min) pushes it back.
- To test reminders without waiting: `INARI_LEMBRETE_SEGUNDOS=20 build/Inari.app/Contents/MacOS/Inari` makes both fire every 20 s, at any hour (a testing tool, not for daily use).

### The fox

- With the island open, a click on the fox picks a happy gesture (petting, celebrating, waving or a trophy, never the same twice in a row). Six clicks within a minute make it grumble and stay cross for 2 minutes, ignoring clicks.
- While a water or stretch reminder is open, it keeps drinking or stretching (alternating if both are open); when you confirm, it celebrates and drops that reminder. While cross, the reminder or celebration plays once and it goes back to the cross face until the 2 minutes are up; then the open reminder loops again.
- Which pose shows when (decided by `HumorDaRaposinha`):
  - **For as long as it lasts** (earlier wins): cross · open reminder · holding an hourglass (request waiting in the Claude app) · listening (pending notification) · typing (a Claude is working) · sad (quota nearly gone) · asleep (10 minutes with nothing; it yawns first and wakes up on the next event) · idle.
  - **Once:** permission request or question → talks ~2 s · Claude replied → talks ~3 s · stopped session → taps impatiently · failed turn → startled · suggested session → surprised · session started or ended → waves hello or goodbye · third Claude working at once → tired, sweating · approve → celebrates · deny → grumbles · dismiss → hides · account switch → changes hats · opening the island with notifications → reads the note.
  - **On standby** it does its own things, picked every 6–18 s: blinking, tilting its head, glancing aside or up, yawning, scratching an ear, sniffing, peeking, thinking, reading the note, typing (~8 s) and listening to music (~20 s, with headphones).
- Artwork: idle, blink and talk come from kit v1.3 (`Recursos/raposinha/v13-*`); the other 27 poses come from kit v1.4 (the cross face is the grumble's action pose), as PNG frames in `Recursos/raposinha/kit/<sequence>/`. An action moves to the pose, spends ~1.5 s going back and forth in the kit's `acao` span and returns to idle (~2.2 s in total, 80 ms frames); listening enters through the kit's transition and loops. A 120 ms dissolve applies only to sequences with fewer than 6 frames. The idle head tilt is done in code. Without a kit asset the app uses the old one. With Reduce Motion, each reaction shows the middle pose of the action.
- New kit artwork: `scripts/importar-sequencias-do-kit.sh <kit's inari folder> <sequence>...` downsizes the PNGs to 320 px and updates `kit/sequencias.json` (frames, durations, loop, entry transition and the `acao` span, converted to start at 0); no code changes needed.

## Settings

A separate window (gear on the island → **Todas as configurações**, All settings) with a sidebar: **Geral** (General: open at login, sound, hooks, quit), **Ilha** (Island), **Lembretes** (Reminders), **Contas** (Accounts) and **GitHub**.

To add a section: create `Sources/Inari/Configuracoes/Secao<Name>.swift` with an `extension SecaoDeConfiguracao { static let … }` and add it to the list in `Configuracoes/Catalogo.swift`. `ordem` (order) sets the position (Geral 10, Ilha 20, Lembretes 30, Contas 40, GitHub 45).

## Known limits

- If Inari is closed, frozen, or the hook gives up (300 ms without acknowledgement, 120 s of waiting), Claude Code shows its native prompt. Nothing gets stuck.
- Cards live only in memory: restarting the app clears them.
- The Claude desktop app kills idle processes, so `SessionEnd` with `reason: "other"` does not clear a stopped session.
- The **Abrir no Claude** (Open in Claude) link only reaches the right session in the desktop app (`local_...`); otherwise it just opens the app.
- The local identity is not from Apple: on another Mac, Gatekeeper asks for confirmation, as with ad hoc signing.
- Two backups within the same second fail; if Claude Code writes `settings.json` at the same time as Inari, one of the two writes may be lost.

## Support Inari

If this project helps you, you can support the work:

- **GitHub Sponsors:** [github.com/sponsors/ichikawacraice](https://github.com/sponsors/ichikawacraice) (card, from any country; one-time or monthly).
- **Pix (Brazil):** random key `958e7deb-7a3b-4ebe-a67d-814492f398b7`.

  <img src="docs/imagens/pix-qr.png" alt="Pix QR code for the key 958e7deb-7a3b-4ebe-a67d-814492f398b7, open amount" width="180">

  Pix copy and paste: `00020126580014br.gov.bcb.pix0136958e7deb-7a3b-4ebe-a67d-814492f398b75204000053039865802BR5905INARI6009SAO PAULO62070503***6304B6AD`

Any amount helps. Thank you! 🧡

## Development

The work branch is `develop`. Code identifiers and interface strings are in Portuguese.

- `swift build`, `swift test` (full suite).
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
- To keep a daily-use copy up to date with `origin/develop`, run `scripts/voltar-para-develop.sh`: it builds in its own worktree, copies the app to a fixed location, closes the running Inari and opens the new one (override the locations with `INARI_APP_DEVELOP` and `INARI_PASTA_DEVELOP`; the defaults are at the top of the script). Run it after testing a build of your own and after every merge into `develop`. Install the hooks from that copy, so they do not point at a worktree that disappears.
- Icon: `scripts/icone/AppIcon.icns` is generated from `scripts/icone/raposinha-1024.png` by `swift scripts/icone/gerar-icone.swift scripts/icone/raposinha-1024.png scripts/icone/AppIcon.icns`. If the artwork changes, regenerate it and commit the `.icns`.
- Original plan: [`docs/planos/2026-12-03-inari-v1.md`](docs/planos/2026-12-03-inari-v1.md) (in Portuguese).

## License

The code is MIT ([LICENSE](LICENSE)). The fox character and its artwork (`Sources/Inari/Recursos/raposinha/`, `scripts/icone/`) are **all rights reserved** ([LICENSE-ARTWORK](LICENSE-ARTWORK)): they ship with Inari but may not be reused elsewhere without permission.
