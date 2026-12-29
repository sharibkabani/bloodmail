# Using Bloodmail

To install it and sign in, see the [README](README.md).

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
- **Sidebar**: drag a line up or down. A label can go to the top, and back under its account. Folders inside a folder are folded away under it: click the arrow to open or fold it.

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

The inbox opens on Primary, and only Primary counts towards the number in the sidebar and on the Dock icon. For Gmail, the tabs follow Google's own categories, so Primary here is Primary there. If you have turned off a tab in Gmail, such as Updates, its mail is in Primary there, and so it is here; it is under its own tab as well. Receipts and bills among the updates go to Business. For everyone else, Bloodmail sorts by sender and subject on this Mac. Hide a tab, and its mail moves to Primary.

Add as many accounts as you like, up to 12 syncing at once. Each has its labels under its address. Their mail comes together in one inbox, unless Settings, Accounts says to keep the inboxes separate.

Deleting a label in Gmail leaves its mail in Archive. On other servers, deleting a folder would destroy the mail in it, so Bloodmail moves that to the bin first.

## Limits

- After `⌘Q`, no mail is fetched, no notification appears, and nothing snoozed or scheduled happens until you open it again.
- Emptying the bin deletes everything in it on the server too, including mail too old to be shown here.
- Gmail is asked for new mail every 3 seconds, because it announces it 20 to 45 seconds late on its own. Other servers announce it themselves and are asked every 30 seconds in case.
- Promotions and social mail don't notify, and a Focus mode on your Mac silences Bloodmail like any other app unless you allow it there.
- Signatures stay on this Mac. So does mail scheduled for later, until it leaves.
- The copy in Sent does not say who was in Bcc.
- The newest 1,000 messages of each account are kept whole on this Mac. Older ones load as you scroll and their text arrives when they are on screen.
- Mail in old non-Western character sets can show wrong characters.
- Many newer personal Outlook accounts can't send from here: Microsoft has turned that off for them, in every app that uses SMTP. Reading works.
- Proton Mail Bridge isn't supported: Bloodmail refuses its self-made certificate.
