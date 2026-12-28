# Bloodmail

A fast, quiet mail app for the Mac, written in [Blood](https://github.com/anomalyco/blood). Black, white, and one red.

![The inbox](assets/screenshot.png)

**[Download](https://github.com/sharibkabani/bloodmail/releases)** for macOS 15 or later, on Apple silicon and Intel. Open it, drag Bloodmail to Applications, and it keeps itself up to date from there. [What is new](CHANGELOG.md) · [Privacy](PRIVACY.md)

A 13 MB download. With 20,000 messages on an M-series Mac the mailbox loads in about 23 ms, a search key takes 2 ms, and archiving takes 6 ms (`bench.blood`). Mail itself is drawn by WebKit, the engine in Safari, which macOS already has.

## Build

You need Blood 0.0.25 and Xcode's command line tools.

```bash
sh scripts/package-mac.sh
```

This makes `.build/Bloodmail.app`. `open .build` shows it; drag it to Applications. Unless you set `SIGN_ID` to one of your signing identities, every build looks like a new app to macOS, which will ask again before letting it read your saved passwords.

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

### Client ID for Microsoft

1. In the [Entra admin center](https://entra.microsoft.com), open App registrations and choose New registration.
2. Allow accounts in any organizational directory and personal Microsoft accounts.
3. Under Redirect URI choose "Public client/native" and enter `http://localhost`.
4. Under Authentication, allow public client flows.
5. Copy the Application (client) ID into Bloodmail. There is no secret.

### Client ID for Google

1. In the [Google Cloud console](https://console.cloud.google.com/apis/credentials), create a project and set up the consent screen. Add your address as a test user.
2. Create an OAuth client ID of type "Desktop app".
3. Paste the client ID and secret into Bloodmail.

While the project is in testing, Google signs you out every 7 days. An app password avoids that.

## Keys

Press `?` for the list and `⌘K` for every command. The File, Mailbox and Message menus show them too, and so does resting the pointer on a button. Every key below except the last four can be changed in Settings.

| | |
|---|---|
| `J` `K` | Next, previous |
| `E` `#` `!` | Archive, bin, junk |
| `Z` | Undo. Works for sent mail too, for as long as you set |
| `H` | Snooze |
| `V` | Move to a folder |
| `X`, `⇧J` `⇧K`, `⌘A` | Select several |
| `C` `R` `A` `F` | Write, reply, reply all, forward |
| `/` | Search all mail |
| `⌘F` `⌘P` | Find in the message, print it |
| `⌘+` `⌘-` `⌘0` | Message text size |
| `1`–`6` | The inbox tabs, from the left |
| `Space` | Read on |
| `⌘Return` | Send |
| `⌘,` | Settings |

Right-click mail, a label, an account, or the Dock icon for what you can do with it. Drag mail onto a label to move it, or onto a tab to teach Bloodmail where that sender belongs.

Write with bold, lists, links and quotes; `⌘B`, `⌘I`, `⌘U` and `⌘K` do what you expect, and misspelled words are underlined. Paste a screenshot into the text, or drop a file anywhere on the message to attach it. Replies and forwards keep the original's design. Your name and signature, one each per account, are in Settings.

Click an attachment to look at it, or the arrow beside it to save it. To mark a whole mailbox read, or empty the bin or junk, right-click it in the sidebar.

The red button only hides the window: mail keeps arriving, and the Dock icon brings it back. `⌘Q` quits.

Drag the lines between the sidebar, the list and the message to resize them. Double-click one to put it back. Where the names of the tabs don't all fit, only the chosen one has its name.

## Search

`/` searches all your mail. What is on this Mac shows as you type; a moment later the mail server is asked as well, for the text of older mail and for folders you have never opened, and what it finds joins the list. Only the bin and junk are left out. Offline, it says that it can only see this Mac.

Narrow it by typing, or click the filters under the field:

| | |
|---|---|
| `from:ada` `to:bo@x.org` | Who it is from, or to |
| `subject:lease` | Words in the subject |
| `has:attachment` | With a file |
| `is:unread` `is:read` `is:starred` | |
| `after:2026-12-01` `before:2026-12` | A day, a month or a year |
| `"storage room"` | Exactly these words, together |

## Make it yours

Everything moves by dragging, and what is in the way makes room.

- **Panes**: point at the top of the sidebar, the list or the message, and drag the handle that shows. Any order works.
- **Tabs**: drag one along the row, or into the sidebar, where it becomes a line of its own. Drag it back the same way.
- **Sidebar**: drag a line up or down. A label can go to the top, and back under its account.

Escape, or letting go over nothing, puts it back. Right-click a tab or a line to move or hide it without dragging. Settings, Layout does all of this too, brings back what you have hidden, and has **Reset layout**. The inbox and the tab with all mail can move but not hide, so no mail is ever out of reach.

## Settings

`⌘,`, the gear at the bottom left, or the Bloodmail menu. Click, or use the arrow keys and Return. Typing finds any setting in any section.

- **General**: what may notify you, how long sending can be undone, pictures, open at login, default mail app.
- **Appearance**: light, dark or match the Mac, the accent color (nine of them, or any hue), message text size, a roomy or compact list, animations. Every accent is adjusted until it can be read on black and on white.
- **Layout**: where the panes are, which kinds of mail are tabs, sidebar lines or hidden, and Reset layout.
- **Hotkeys**: click an action and press its new key. If another action has that key, it asks first.
- **Accounts**: the name people see, signature, sign in again, remove, add. With more than one, merge their inboxes, keep them separate, or have both. Notifications then say which address the mail came to, each account can be told not to send any, and a color marks its mail where accounts are together.
- **Help**: report a bug, suggest an idea.

## The inbox

The inbox opens on Primary, and only Primary counts towards the number in the sidebar and on the Dock icon. For Gmail, the tabs follow Google's own categories, so Primary here is Primary there; receipts and bills among its updates go to Business. For everyone else, Bloodmail sorts by sender and subject on this Mac.

Add as many accounts as you like, up to 12 syncing at once. Each has its labels under its address. Their mail comes together in one inbox, unless Settings, Accounts says to keep the inboxes separate.

Deleting a label in Gmail leaves its mail in Archive. On other servers, deleting a folder would destroy the mail in it, so Bloodmail moves that to the bin first.

## Privacy

No servers of ours, no accounts, no analytics. [PRIVACY.md](PRIVACY.md) lists everything Bloodmail connects to, and what it keeps on your Mac.

## Limits

- After `⌘Q`, no mail is fetched, no notification appears, and nothing snoozed or scheduled happens until you open it again.
- Emptying the bin deletes everything in it on the server too, including mail too old to be shown here.
- Gmail is asked for new mail every 3 seconds, because it announces it 20 to 45 seconds late on its own. Other servers announce it themselves and are asked every 30 seconds in case.
- Promotions and social mail don't notify, and a Focus mode on your Mac silences Bloodmail like any other app unless you allow it there.
- Signatures stay on this Mac. So does mail scheduled for later, until it leaves.
- The copy in Sent does not say who was in Bcc.
- The newest 1,000 messages of each account are kept whole on this Mac. Older ones load as you scroll and their text arrives when they are on screen.
- Mail in old non-Western character sets can show wrong characters.
- Proton Mail Bridge isn't supported: Bloodmail refuses its self-made certificate.

## Working on it

```bash
blood test *_tests.blood
```

Before every install, go through [test/DAILY.md](test/DAILY.md) by hand.

`sh test/mac/run.sh` clicks every kind of link in the message view, searches it, writes a message with real keys and pastes, and connects to a dozen real mail servers without signing in. `test/server/run.sh` starts a throwaway mail server in Docker, and `blood run bloodmail.live.main` then plays two people writing to each other through it. `blood run bloodmail.demo.main -- OUT_DIR` draws every screen to a file, except the message itself, which only WebKit can draw.

To release: raise the version in `package.blood` and `settings.blood`, say what is new in `CHANGELOG.md`, commit, push, and run `sh scripts/release.sh`. It builds for both kinds of Mac, has Apple notarize the result, signs the update and publishes it. `REHEARSE=1` stops before Apple and GitHub.

## License

[MIT](LICENSE). The app also carries [Sparkle](https://sparkle-project.org), which installs its updates, and parts of Blood; their licenses are inside it, in `Licenses.txt`.
