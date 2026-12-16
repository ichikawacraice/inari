<div align="center">

<img src="docs/imagens/readme/heroi.gif" alt="Inari's little fox blinking, waving, typing, reading a note, celebrating and dancing" width="200">

# Inari

**Claude Code needs you? Inari tells you, right at the top of your Mac.**

A black island that lives on the notch, with a little fox inside. Permission requests, questions, stopped sessions and your quota show up there, and you answer without hunting for the right window.

[![macOS 15+](https://img.shields.io/badge/macOS-15%2B-000?logo=apple&logoColor=white)](#get-started)
[![Swift 6](https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white)](Package.swift)
[![License: MIT](https://img.shields.io/badge/code-MIT-ea7a2e)](LICENSE)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E2%9D%A4-ea4aaa?logo=githubsponsors&logoColor=white)](https://github.com/sponsors/ichikawacraice)
[![Pix](https://img.shields.io/badge/Pix-QR%20code-32bcad?logo=pix&logoColor=white)](#support-inari)

[Get started](#get-started) · [What it does](#what-it-does) · [Meet the fox](#meet-the-fox) · [Privacy](#privacy-and-permissions) · [Reference](#reference)

</div>

<br>

<p align="center">
  <img src="docs/imagens/readme/pilula.png" alt="The closed island: 'Allow Bash · my-app', 2 notifications and 62% of the quota used" width="360">
</p>

<p align="center">
  <img src="docs/imagens/readme/ilha-cartoes.png" alt="The open island with two cards: a permission request to run 'npm test' with Allow and Deny, and a question 'Which database should the API use?' with Postgres and SQLite" width="560">
</p>

## Why Inari

You run Claude Code in a few sessions at once, switch to the browser for a minute, and one of them sits there for twenty, waiting for an **Allow**. Inari fixes that:

- 🔔 **Nothing waits unseen.** Every request that needs you becomes a card in the island, and the closed pill shows the top one, how many are waiting and your quota.
- ⚡ **Answer in place.** **Allow**, **Deny** or pick an option right on the card (Enter acts on the top card). If you don't, Claude Code's own prompt takes over: nothing gets stuck.
- 📊 **Know your quota.** The 5-hour and weekly usage of the account in use, a ring on the pill, and account switching.
- 🦊 **A fox that keeps you company.** It listens when something arrives, types while Claude works, celebrates what you approve and reminds you to drink water.

## Get started

You need **macOS 15 or later**, **[Claude Code](https://docs.claude.com/en/docs/claude-code/overview)** and a **Swift 6 toolchain** (the Command Line Tools are enough; Xcode itself is not needed). There is no prebuilt download yet: you build it from this repository.

```bash
git clone https://github.com/ichikawacraice/inari.git
cd inari
scripts/criar-identidade.sh   # once per Mac: a local signing identity (see Reference → Code signing)
scripts/montar-app.sh         # builds and signs build/Inari.app
```

1. Copy `build/Inari.app` to `/Applications` and open it. A black pill appears at the top of the screen, on the notch if your Mac has one.
2. Click the pill → gear → **All settings** → **Connections**. It shows everything Inari reads (Orca, Claude Code, Codex, ichikawa-plugins, GitHub, Music, Calendar), whether each was found on this Mac, whether it is on and what it installs, and suggests turning on what it found.
   - **Orca:** nothing to install. Questions and waits from Orca sessions become cards.
   - **Claude Code or Codex outside Orca:** **Install hooks**. Inari lists the events before writing to `~/.claude/settings.json` (or `~/.codex/hooks.json`) and shows the backup path afterwards. Then start a new session (hooks are read when a session starts).

That's it. Click the pill to open the island; Esc or a click outside closes it.

The **Install hooks** button is disabled outside an `.app` (for example with `swift run`), because the hook path written to `settings.json` is the `inari-hook` inside the running app. If you move the app, install the hooks again.

> [!TIP]
> Inari works on its own. It goes further with **[ichikawa-plugins](https://github.com/ichikawacraice/ichikawa-plugins)**, a Claude Code kit of orchestrated sessions whose questions waiting for you show up in Inari's **Questions** tab. Without it, that tab is hidden and nothing else changes.

## What it does

<table>
  <tr>
    <td width="120" align="center"><img src="docs/imagens/readme/ouvindo.gif" alt="The fox listening with its ears up" width="110"></td>
    <td><b>Cards for what needs you.</b> Permission requests and questions you answer right there, stopped sessions, failed turns, suggested sessions, and sessions that look stuck or looping. A request you leave unanswered stays as a reminder until it is decided in the Claude app.</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/imagens/readme/cota.gif" alt="The fox sad as the quota runs out, then happy when it renews" width="110"></td>
    <td><b>Accounts and quota.</b> The 5-hour and weekly usage of the account in use, account switching, and resuming Claude app sessions that stopped on quota once it comes back. Orca chats are resumed by Orca itself (its <b>Continue chats automatically when a usage limit resets</b> setting), so Inari does not send them a second "continue".</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/imagens/readme/comemorando.gif" alt="The fox celebrating with confetti and a trophy" width="110"></td>
    <td><b>GitHub.</b> Mentions, review requests and activity on what you opened, read through the <code>gh</code> CLI.</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/imagens/readme/digitando.gif" alt="The fox typing on a little keyboard" width="110"></td>
    <td><b>Claude Code and Codex.</b> It takes hooks from Claude Code and from the Codex CLI. In <b>Orca</b> it needs no hooks at all: a session that ends its turn with a question, or stops on a request in Orca, becomes a card you can answer from the island (<b>Settings</b> → <b>Connections</b> → <b>Orca</b>). A hook fired inside an Orca terminal or chat (Orca sets <code>ORCA_AGENT_HOOK_PORT</code> or <code>ORCA_STRUCTURED_SESSION=1</code>) is ignored while Orca is on, so the same session never shows two cards. The <b>Sessions</b> tab lists your Orca sessions by project; <b>Show only Orca</b> hides the Claude app sessions and open kit items. The <b>Schedule</b> tab sends a request to a session at a set time or when the quota renews: to an Orca chat, a new Orca session in a workspace, or the Claude app.</td>
  </tr>
  <tr>
    <td align="center"><img src="docs/imagens/readme/bebendo-agua.gif" alt="The fox drinking water and stretching" width="110"></td>
    <td><b>Small comforts.</b> Reminders to drink water and stretch, quick reminders typed as "3pm call mom", the music now playing, and a meeting mode that hides the cards while you share your screen. With <b>Settings</b> → <b>Meetings</b> on, it reads the Mac's Calendar (Google accounts included, if you added them there): a card 10 and 1 minutes before each meeting with its time and attendees, a <b>Join</b> button when the event has a Meet, Zoom or Teams link, and meeting mode on its own for the length of the event. All-day events and the ones you declined are skipped. The <b>timer</b> button next to meeting mode starts a <b>Focus</b> of 25 minutes (15 or 50 in <b>Settings</b> → <b>Island</b>): no sound, the island stays closed and the pill shows the minutes left in grey. Session questions and permission requests still come through, so no agent sits blocked for half an hour. A calendar meeting takes over during a Focus, and the Focus picks up after it if there is time left. At the end, a card tells you how many alerts and questions came in, and the fox celebrates. The first time you open the island each day (or when the Mac wakes after 6 a.m.), a <b>Good morning</b> card sums up your day: the next meetings, PRs waiting for your review, Orca sessions finished and questions open, kit deliveries since yesterday and the 5-hour and weekly quota of the account in use. Each block opens its tab; blocks with nothing to show are left out. Turn it off or change the hour in <b>Settings</b> → <b>Island</b>.</td>
  </tr>
</table>

The interface is in **English** and **Brazilian Portuguese**. It follows the macOS language (English if it speaks none of yours); **All settings** → **General** → **Language** picks one for good.

## Meet the fox

<p align="center">
  <img src="docs/imagens/readme/cartela.png" alt="Sixteen poses of the fox: waving, celebrating, typing, with headphones, drinking water, reading a note, thinking, surprised, asleep, with coffee, watering a plant, taking a selfie, eating an onigiri, playing the ukulele, dancing, blowing a kiss" width="760">
</p>

The fox is not decoration: its face tells you what your sessions are up to before you open anything.

| | | | |
|:-:|:-:|:-:|:-:|
| <img src="docs/imagens/readme/ouvindo.gif" alt="Listening" width="110"> | <img src="docs/imagens/readme/digitando.gif" alt="Typing" width="110"> | <img src="docs/imagens/readme/ouvindo-musica.gif" alt="Listening to music" width="110"> | <img src="docs/imagens/readme/dormindo.gif" alt="Yawning and sleeping" width="110"> |
| **Listening**<br>something is waiting for you | **Typing**<br>a Claude is working | **Music**<br>while something plays | **Asleep**<br>10 minutes with nothing |
| <img src="docs/imagens/readme/comemorando.gif" alt="Celebrating" width="110"> | <img src="docs/imagens/readme/resmungo.gif" alt="Grumbling" width="110"> | <img src="docs/imagens/readme/cota.gif" alt="Quota running out" width="110"> | <img src="docs/imagens/readme/bebendo-agua.gif" alt="Drinking water" width="110"> |
| **Celebrating**<br>you approved, a PR merged | **Grumbling**<br>you denied (or petted it six times) | **Sad**<br>quota nearly gone | **Water break**<br>your reminder is due |

- **Pet it:** with the island open, click the fox for a happy gesture.
- **Dress it up:** the **Shop** tab has a fitting room with hats and accessories; save two or more outfits and it takes turns wearing them. On holidays the shop shows a seasonal theme (Christmas, Easter, Festa Junina and more).
- **Let it loose:** the fox can leave the island and sit anywhere on your screen, in a window you drag around. Drag it out of the open island to let it loose.

## Privacy and permissions

- **No Inari server.** The hook (`inari-hook`) talks to the app over a local socket. Inari only reaches services you already use, with your own logins: Anthropic's API to read your Claude quota, OpenAI's for the Codex quota, and GitHub through `gh`.
- **Your settings are backed up.** Installing or removing hooks touches only Inari's entries in `~/.claude/settings.json`, and makes a backup first.
- **Accessibility is optional.** It is used only to press **Create session**, **Do it here** and **Discard** in the Claude app from a suggested-session card (asked once, or in **Settings** → **General**). This needs the Claude app in Portuguese, since Inari finds those buttons by their Portuguese labels. Without it, the card just opens the session.
- **Calendar is optional.** Inari asks for it only when you turn on **Meetings** (in **Settings** → **Connections** or **Meetings**, or in the first-run guide). Events are read on your Mac and never leave it. To use Google Calendar, **Add Google account** in **Connections** opens System Settings › Internet Accounts; Inari never sees that login. If you declined before, the setting explains it and opens System Settings › Privacy & Security › Calendars.
- **Cards live only in memory:** restarting the app clears them.
- **Accounts you remove** leave the list, but their login is kept in a `removidas/` folder next to the others, so nothing is deleted.

Contracts and socket format: [`docs/contratos.md`](docs/contratos.md) (in Portuguese).

## Reference

<details>
<summary><b>Code signing</b></summary>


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

</details>

<details>
<summary><b>Uninstall</b></summary>


1. In **All settings** → **Connections**, click **Remove hooks** (Claude Code and Codex). It removes only Inari's entries and makes a backup first.
2. If it was on, turn off **Open at login**.
3. Quit Inari and delete `/Applications/Inari.app` and, if you like, `~/Library/Application Support/Inari/`.

The `~/.claude/settings.json.bak-inari-*` backups stay; delete them whenever you want.

</details>

<details>
<summary><b>The island, in detail</b></summary>


- There is no menu bar icon: the pill at the top (on the notch, on MacBooks that have one) plays that role. Click it to open; **Collapse**, Esc or a click outside closes it. The pin next to **Collapse** (or **Keep open** in Settings → Island) keeps it open: pinned, only **Collapse** or the global shortcut close it, and it opens on its own when Inari starts.
- Closed, the pill shows the title of the top card (the one Enter acts on, e.g. "Allow Bash · inari"), the number of notifications and the highest quota of the account in use, 5-hour or weekly (orange ring; red from 90%; grey when the reading is more than 10 minutes old; the tooltip says which window). With a notch, the title sits to its right; the pill widens up to 640 pt and truncates the rest with "…". The orange dot pulses when a new notification arrives. **Show quota in the bar** turns the quota off.
- An unanswered permission request or question does not disappear: after 115 s Inari releases the hook (the Claude app's own prompt takes over) and the card stays as **Waiting for you in the Claude app**, with **Open session** and **Dismiss**, until the request is decided in the app.
- Tabs include **Needs you** (reminders and notifications), **Accounts** and **Settings** (the most used ones), plus **Questions** when ichikawa-plugins is installed and **Music** while something is playing.
- **Schedule** tab: schedule a request for a session, or for a new session in a folder, at a set time or when the quota renews. If the Mac was asleep, it is sent when it wakes.
- **Quick reminders**: type a line in the field at the top of the **Schedule** tab and press Return. The time comes first: `15h ligar pro João`, `15:30 meeting`, `3pm call`, `em 20 min tirar o bolo`, `in 10 min call mom`, `amanhã 9h pagar boleto`, `tomorrow 9:30 am standup`. A time already past today means tomorrow; a line without a recognizable time is refused, never guessed. When it is due, an orange card shows the text with **Done** and **Snooze 10 min**; pending ones are listed in the tab with ✕ to cancel. They are saved in `agenda.json` with the scheduled requests. If the island will not open on its own (meeting mode or **Open on its own for alerts** off), a macOS notification goes out too, if you already allowed Inari's notifications.
- **Compact** and **Normal** sizes. Screen: the one with the notch, a screen by name, the one under the mouse or the main one. If the chosen screen is disconnected the island moves to the main one, and returns when the screen comes back.
- **Water** and **stretch** reminders: set interval, hours and days in **All settings** → **Reminders**. **Drank** and **Stretched** reset the timer; **Snooze 10 min** pushes it back.
- To test reminders without waiting: `INARI_LEMBRETE_SEGUNDOS=20 build/Inari.app/Contents/MacOS/Inari` makes both fire every 20 s, at any hour (a testing tool, not for daily use).

</details>

<details>
<summary><b>The fox, in detail</b></summary>


- With the island open, a click on the fox picks a happy gesture (petting, celebrating, waving or a trophy, never the same twice in a row). Six clicks within a minute make it grumble and stay cross for 2 minutes, ignoring clicks.
- While a water or stretch reminder is open, it keeps drinking or stretching (alternating if both are open); when you confirm, it celebrates and drops that reminder. While cross, the reminder or celebration plays once and it goes back to the cross face until the 2 minutes are up; then the open reminder loops again.
- Which pose shows when (decided by `HumorDaRaposinha`):
  - **For as long as it lasts** (earlier wins): cross · open reminder · holding an hourglass (request waiting in the Claude app) · listening (pending notification) · typing (a Claude is working) · sad (quota nearly gone) · asleep (10 minutes with nothing; it yawns first and wakes up on the next event) · idle.
  - **Once:** permission request or question → talks ~2 s · Claude replied → talks ~3 s · stopped session → taps impatiently · failed turn → startled · suggested session → surprised · session started or ended → waves hello or goodbye · third Claude working at once → tired, sweating · approve → celebrates · deny → grumbles · dismiss → hides · account switch → changes hats · opening the island with notifications → reads the note.
  - **On standby** it does its own things, picked every 6–18 s: blinking, tilting its head, glancing aside or up, yawning, scratching an ear, sniffing, peeking, thinking, reading the note, typing (~8 s) and listening to music (~20 s, with headphones).
- Artwork: idle, blink and talk come from kit v1.3 (`Recursos/raposinha/v13-*`); the other 27 poses come from kit v1.4 (the cross face is the grumble's action pose), as PNG frames in `Recursos/raposinha/kit/<sequence>/`. An action moves to the pose, spends ~1.5 s going back and forth in the kit's `acao` span and returns to idle (~2.2 s in total, 80 ms frames); listening enters through the kit's transition and loops. A 120 ms dissolve applies only to sequences with fewer than 6 frames. The idle head tilt is done in code. Without a kit asset the app uses the old one. With Reduce Motion, each reaction shows the middle pose of the action.
- New kit artwork: `scripts/importar-sequencias-do-kit.sh <kit's inari folder> <sequence>...` downsizes the PNGs to 320 px and updates `kit/sequencias.json` (frames, durations, loop, entry transition and the `acao` span, converted to start at 0); no code changes needed.

</details>

<details>
<summary><b>Settings</b></summary>


A separate window (gear on the island → **All settings**) with a sidebar: **General** (language, open at login, sound, shortcut, quit), **Connections** (Orca, Claude Code and Codex hooks, ichikawa-plugins, GitHub, Music, Calendar), **Island**, **Reminders**, **Meetings** and **Accounts** (add, rename, remove and switch accounts, same panel as the island).

To add a section: create `Sources/Inari/Configuracoes/Secao<Name>.swift` with an `extension SecaoDeConfiguracao { static let … }` and add it to the list in `Configuracoes/Catalogo.swift`. `ordem` (order) sets the position (Geral 10, Conexões 15, Ilha 20, Lembretes 30, Reuniões 35, Contas 40).

</details>

<details>
<summary><b>Known limits</b></summary>


- If Inari is closed, frozen, or the hook gives up (300 ms without acknowledgement, 120 s of waiting), Claude Code shows its native prompt. Nothing gets stuck.
- Cards live only in memory: restarting the app clears them.
- The Claude desktop app kills idle processes, so `SessionEnd` with `reason: "other"` does not clear a stopped session.
- The **Open in Claude** link only reaches the right session in the desktop app (`local_...`); otherwise it just opens the app.
- The local identity is not from Apple: on another Mac, Gatekeeper asks for confirmation, as with ad hoc signing.
- Two backups within the same second fail; if Claude Code writes `settings.json` at the same time as Inari, one of the two writes may be lost.

</details>

<details>
<summary><b>Development</b></summary>


The work branch is `develop`. Code identifiers and interface strings are in Portuguese.

- `swift build`, `swift test` (full suite).
- Gate: `swift test` + `swift build` + `scripts/montar-app.sh`.
- To keep a daily-use copy up to date with `origin/develop`, run `scripts/voltar-para-develop.sh`: it builds in its own worktree, copies the app to a fixed location, closes the running Inari and opens the new one (override the locations with `INARI_APP_DEVELOP` and `INARI_PASTA_DEVELOP`; the defaults are at the top of the script). Run it after testing a build of your own and after every merge into `develop`. Install the hooks from that copy, so they do not point at a worktree that disappears.
- Icon: `scripts/icone/AppIcon.icns` is generated from `scripts/icone/raposinha-1024.png` by `swift scripts/icone/gerar-icone.swift scripts/icone/raposinha-1024.png scripts/icone/AppIcon.icns`. If the artwork changes, regenerate it and commit the `.icns`.
- README images: `scripts/readme/gerar-gifs.sh` rebuilds the fox gifs from the kit frames; `INARI_VITRINE="$PWD/docs/imagens/readme" swift test --filter VitrineDoReadme` renders the island pictures with sample data; `scripts/readme/conferir-links.sh` checks that every local path in the README exists.
- Original plan: [`docs/planos/2026-12-03-inari-v1.md`](docs/planos/2026-12-03-inari-v1.md) (in Portuguese).

</details>

## Support Inari

<img src="docs/imagens/readme/comemorando.gif" alt="The fox celebrating" width="90" align="right">


If this project helps you, you can support the work:

- **GitHub Sponsors:** [github.com/sponsors/ichikawacraice](https://github.com/sponsors/ichikawacraice) (card, from any country; one-time or monthly).
- **Pix (Brazil):** random key `958e7deb-7a3b-4ebe-a67d-814492f398b7`.

  <img src="docs/imagens/pix-qr.png" alt="Pix QR code for the key 958e7deb-7a3b-4ebe-a67d-814492f398b7, open amount" width="180">

  Pix copy and paste: `00020126580014br.gov.bcb.pix0136958e7deb-7a3b-4ebe-a67d-814492f398b75204000053039865802BR5905INARI6009SAO PAULO62070503***6304B6AD`

Any amount helps. Thank you! 🧡

## License

The code is MIT ([LICENSE](LICENSE)). The fox character and its artwork (`Sources/Inari/Recursos/raposinha/`, `scripts/icone/` and the images in `docs/imagens/readme/`) are **all rights reserved** ([LICENSE-ARTWORK](LICENSE-ARTWORK)): they ship with Inari but may not be reused elsewhere without permission.
