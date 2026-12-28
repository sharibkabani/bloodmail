# Roadmap to a public release

Done so far: reading, writing, several accounts, inbox sorting, search, snooze, undo, send later,
labels, signatures, notifications within seconds, light and dark.

Each stage ends with the automatic tests, [test/DAILY.md](test/DAILY.md) by hand, and an install.

## Stage 3: make it yours

A Settings window that covers everything, in sections.

- **General**: open at login, default mail app, notifications per account, how long Undo lasts, start on which tab.
- **Appearance**: light, dark or match the Mac; accent colour, with blood red as the default; text size; roomy or compact rows.
- **Layout**: drag the three panes into any order, so the sidebar can sit on the right and the message on the left. Drag sidebar lines to reorder them, and hide ones you don't use.
- **Tabs**: reorder, hide, or drag one into the sidebar and back.
- **Shortcuts**: change the key for every action. It warns when a key is taken. One button puts them all back.
- **Accounts**: name, colour, signature, sign in again, remove.
- "Reset layout" always works, so nobody can get stuck.
- A full menu bar (File, Edit, View, Mailbox, Message, Help) and a name on every icon button when you point at it.

Not planned: placing things at any point on the screen. Panes, lines, tabs and toolbar buttons move
between fixed places, so every layout stays usable.

## Stage 4: the missing mail basics

Found by going through the app, most important first.

1. **Search all mail.** It only searches mail already on this Mac. Ask the server too, and add `from:`, `to:`, `has:attachment`, `is:unread`, `before:` and `after:`.
2. **Drafts on every device.** They stay on this Mac today. Save them to the account's Drafts folder.
3. **Old character sets.** Some Japanese, Chinese, Korean and Russian mail shows wrong characters.
4. **Block a sender.**
5. **Calendar invites**: show them, and answer yes, no or maybe.
6. **Send from another address** (aliases).
7. **Saved replies**, and a reminder when nobody has answered.
8. **Message details**: full headers, and saving a message as a file.

## Stage 5: ship it

- **Opens on any Mac.** Notarized by Apple, one download for Apple silicon and Intel, tested on macOS 15 and later.
- **Updates.** "Check for Updates…" in the Bloodmail menu and a quiet daily check, using Sparkle, which most Mac apps outside the App Store use. One command publishes a new version, and only updates signed with our key install.
- **Outlook sign-in** with a button, using one registration of ours instead of one per person.
- **Report a Bug** in the Help menu and Settings. It opens a GitHub issue with the app and macOS versions filled in, and an email for people without GitHub. You see everything before it is sent, and nothing from your mail is ever included.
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
