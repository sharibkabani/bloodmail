# Roadmap to a public release

Done so far: reading, writing, several accounts, inbox sorting, search, snooze, undo, send later,
labels, signatures, notifications within seconds, light and dark.

Each stage ends with the automatic tests, [test/DAILY.md](test/DAILY.md) by hand, and an install.

## Stage 3: make it yours (done)

- Settings with sections, search, mouse and keys: General, Appearance, Hotkeys, Accounts, Help.
- Light, dark or match the Mac, and any accent color.
- A key of your own for every action.
- The name people see, per account. How long sending can be undone. What may notify.
- Report a bug, from Settings and the Help menu.
- Everything moves: tabs, highlights, windows, themes.
- Panes, tabs and sidebar lines are dragged into any order, tabs into the sidebar and back. Lines and tabs can be hidden, and Reset layout puts it all back.
- Several accounts share one inbox or have one each. Each can have a color and keep quiet, and notifications say which address the mail came to.
- A roomy or compact list, File, Mailbox and Message menus, and the name and key of every icon button when you point at it.

Not planned: placing things at any point on the screen. Panes, lines and tabs move between
fixed places, so every layout stays usable.

## Stage 4: the missing mail basics

Done: search in all mail, on this Mac and on the server, with filters. Drafts on every device: each is
saved to the account's Drafts folder a few seconds after you pause, and a draft changed in two places is kept twice.

Still missing, most important first.

1. **Old character sets.** Some Japanese, Chinese, Korean and Russian mail shows wrong characters.
2. **Block a sender.**
3. **Calendar invites**: show them, and answer yes, no or maybe.
4. **Send from another address** (aliases).
5. **Saved replies**, and a reminder when nobody has answered.
6. **Message details**: full headers, and saving a message as a file.

## Stage 5: ship it

- **Opens on any Mac.** Notarized by Apple, one download for Apple silicon and Intel, tested on macOS 15 and later.
- **Updates.** "Check for Updates…" in the Bloodmail menu and a quiet daily check, using Sparkle, which most Mac apps outside the App Store use. One command publishes a new version, and only updates signed with our key install.
- **Outlook sign-in** with a button, using one registration of ours instead of one per person.
- **Bug reports for everyone.** They open a GitHub issue in this repository, which only its owner can see while it is private. Point them at the public one, and offer an email for people without GitHub.
- **VoiceOver**: pointing at things in Settings, or while a notice is showing, finds the window and not the thing. Moving with the keyboard works.
- **First run**: a short welcome, and Gmail's app password explained step by step.
- **Download page**: a link that always gives the newest version, a privacy page, and release notes.
- **A trial with 5 to 10 people** before the link goes public.

## Needed from the owner

- Notarizing: an app-specific password from the Apple account, saved once on this Mac.
- Outlook: a free app registration in Microsoft Entra.
- A public repository for downloads, updates and bug reports, while this one is private.
- Before going open source: a license.

## Later

- "Sign in with Google" needs Google's review of the app, which can take weeks and may include a yearly security assessment. App passwords work until then, though some work and school accounts don't allow them.
- Windows, Linux and phones.
