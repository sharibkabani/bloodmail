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

Done: one app for Apple silicon and Intel; updates with Sparkle, by themselves once a day or from the Bloodmail menu;
one command that builds, notarizes and publishes; Gmail's app password explained step by step; a privacy page and release notes.

Still open:

- **Apple's approval.** The release script asks for it, but needs the owner's sign-in saved once. Not tried yet.
- **macOS 15 and 26.** Built for them, only run on 27. The Intel half has only run on Apple silicon, translated.
- **Outlook sign-in** with a button, using one registration of ours instead of one per person.
- **Bug reports without GitHub**: an email address for people who have no account there.
- **VoiceOver**: pointing at Settings where it covers an open message finds the message. Moving with the keyboard works.
- **A trial with 5 to 10 people** before the link goes public.

## Needed from the owner

- Notarizing: an app-specific password from the Apple account, saved once on this Mac.
- Outlook: a free app registration in Microsoft Entra.
- The key that signs updates is in the keychain of the Mac that releases. Without a copy of it, nobody can update the app again.

## Later

- "Sign in with Google" needs Google's review of the app, which can take weeks and may include a yearly security assessment. App passwords work until then, though some work and school accounts don't allow them.
- Windows, Linux and phones.
