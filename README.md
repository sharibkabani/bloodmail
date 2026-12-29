<div align="center">

<img src="assets/readme-icon.png" width="128" height="128" alt="Bloodmail's icon: a letter with a bleeding wax seal">

# Bloodmail

A fast, quiet mail app for the Mac, written in [Blood](https://github.com/anomalyco/blood).

[![Release](https://img.shields.io/github/v/release/sharibkabani/bloodmail?color=c43c40&label=release)](https://github.com/sharibkabani/bloodmail/releases/latest)
[![Status: beta](https://img.shields.io/badge/status-beta-c43c40)](#contributing)
[![macOS 15 or later](https://img.shields.io/badge/macOS-15%2B-black?logo=apple)](#install)
[![License: MIT](https://img.shields.io/github/license/sharibkabani/bloodmail?color=black)](LICENSE)

**[Download for Mac](https://github.com/sharibkabani/bloodmail/releases/latest/download/Bloodmail.dmg)** · [Guide](GUIDE.md) · [What is new](CHANGELOG.md) · [Roadmap](ROADMAP.md) · [Privacy](PRIVACY.md)

</div>

> [!NOTE]
> **Bloodmail is in beta.** It is still being built, so expect rough edges and frequent updates. Gmail has had the most use so far; other providers have had little. If something breaks or feels off, [say so](https://github.com/sharibkabani/bloodmail/issues/new). Feedback and contributions are very welcome.

![The inbox](assets/screenshot.png)

## Features

- **Any mail with IMAP.** Gmail, iCloud, Yahoo, Fastmail and the rest, several accounts at once, in one inbox or one each.
- **Fast.** With 20,000 messages on an M4 Mac the mailbox loads in about 26 ms, a search key takes 2.6 ms, and archiving takes 6 ms (`bench.blood`).
- **Small.** A 7.2 MB download. Mail is drawn by WebKit, the engine in Safari, which macOS already has.
- **Search that finds it.** All your mail, on this Mac and on the server, with filters like `from:ada` and `has:attachment`.
- **Everything has a key**, and everything can be clicked. `⌘K` lists every command, and the keys are yours to change.
- **Undo** for nearly everything, sending included.
- **Drafts on every device.** Start one here and finish it on your phone, or the other way round.
- **Yours to arrange.** Drag the panes, the tabs and the sidebar. Light, dark, and any accent color.
- **Private.** No servers of ours, no accounts, no analytics in the app. Tracking pixels are always removed.

## Install

1. [Download Bloodmail](https://github.com/sharibkabani/bloodmail/releases/latest/download/Bloodmail.dmg). It runs on macOS 15 or later, on Apple silicon and Intel.
2. Open the file and drag Bloodmail to Applications.

It looks for updates once a day and asks before it installs one.

## Sign in

Type your address and Bloodmail finds the servers. What it asks for next depends on the provider.

| Provider | What you need |
|---|---|
| Gmail | An [app password](https://myaccount.google.com/apppasswords) (needs 2-Step Verification), or a client ID, below |
| Outlook, Hotmail, Microsoft 365 | A client ID, below. Microsoft no longer accepts passwords |
| iCloud, Yahoo, AOL, Fastmail | An app password from your account's security page |
| GMX, WEB.DE | Your password, after turning on IMAP in their settings |
| Anything else with IMAP and SMTP | Your password. If the servers can't be found, you type them in |

Every connection is encrypted by macOS itself, the same way Safari's are, and a server without a certificate macOS trusts is refused. Passwords and tokens are kept in the Mac keychain.

<details>
<summary><b>Client ID for Microsoft</b></summary>

1. You need a Microsoft directory of your own. A personal Outlook account has none, and the admin center turns it away: "does not exist in tenant 'Microsoft Services'". A [free Azure account](https://azure.microsoft.com/free) comes with one. [Azure for Students](https://azure.microsoft.com/free/students) does too, and asks for no card.
2. In the [Entra admin center](https://entra.microsoft.com), open App registrations and choose New registration.
3. Allow accounts in any organizational directory and personal Microsoft accounts.
4. Under Redirect URI choose "Public client/native" and enter `http://localhost`.
5. Under Authentication, allow public client flows.
6. Copy the Application (client) ID into Bloodmail. There is no secret.
7. For an outlook.com, hotmail.com or live.com address, open Outlook.com's settings, Mail, Forwarding and IMAP, and turn on "Let devices and apps use IMAP". It is [off by default](https://support.microsoft.com/en-us/outlook/pop-imap-and-smtp-settings-for-outlook-com).

Many newer personal Outlook accounts can read mail in apps like this one but not send it. Microsoft refuses with "SmtpClientAuthentication is disabled for the Mailbox", and there is no setting for it.

</details>

<details>
<summary><b>Client ID for Google</b></summary>

1. In the [Google Cloud console](https://console.cloud.google.com/apis/credentials), create a project and set up the consent screen. Add your address as a test user.
2. Create an OAuth client ID of type "Desktop app".
3. Paste the client ID and secret into Bloodmail.

While the project is in testing, Google signs you out every 7 days. An app password avoids that.

</details>

## Using it

Press `?` in the app for the keys and `⌘K` for every command. These cover most days:

| | |
|---|---|
| `J` `K` | Next, previous |
| `E` `#` | Archive, bin |
| `C` `R` `A` `F` | Write, reply, reply all, forward |
| `/` | Search all mail |
| `Z` | Undo |

The [guide](GUIDE.md) has the rest: every key, search filters, arranging the window, settings, and [what Bloodmail can't do](GUIDE.md#limits).

## Build from source

You need Blood 0.0.25 and Xcode's command line tools.

```bash
sh scripts/package-mac.sh
```

This makes `.build/Bloodmail.app`. `open .build` shows it; drag it to Applications. Unless you set `SIGN_ID` to one of your signing identities, every build looks like a new app to macOS, which will ask again before letting it read your saved passwords.

## Contributing

Bloodmail is young, and help of any size makes a difference:

- **Use it and say what is wrong.** Open an [issue](https://github.com/sharibkabani/bloodmail/issues), or use Settings, Help, which fills in your versions. Reports from macOS 15 and 26, Intel Macs, and any mail that isn't Gmail are worth the most right now.
- **Suggest something.** Ideas go in [issues](https://github.com/sharibkabani/bloodmail/issues) too. The [roadmap](ROADMAP.md) says what is planned.
- **Send a pull request.** [CONTRIBUTING.md](CONTRIBUTING.md) says how to build it and run the tests. For anything large, open an issue first.

## License

[MIT](LICENSE). The app also carries [Sparkle](https://sparkle-project.org), which installs its updates, and parts of Blood; their licenses are inside it, in `Licenses.txt`.
