# Privacy

Bloodmail has no servers, no accounts of its own and no analytics. Nobody but you and your mail provider sees your mail.

## What it connects to

- **Your mail provider**, to fetch and send mail. Always encrypted, and only to servers whose certificate macOS trusts.
- **The senders of mail you open**, for the pictures in it, as every mail app does. A sender can tell from that when you opened it. Pictures one pixel in size, which exist to report exactly that, are always removed, and pictures in Junk always wait. To be asked first everywhere, turn off Settings, General, Show pictures in mail.
- **A mailing list**, when you choose Unsubscribe.
- **GitHub**, once a day and when you choose Check for Updates, to ask for the newest version. GitHub sees your IP address and the version you have. To stop the daily check, run `defaults write org.bloodmail.app SUEnableAutomaticChecks -bool NO` in Terminal.
- **While you add an account** whose provider Bloodmail doesn't know: Cloudflare's DNS, Thunderbird's list of providers, and the provider itself are asked for its servers. They get the part of your address after the @, never the part before it.
- **Google or Microsoft**, if you sign in through the browser.

Links open in your browser, and only when you click them.

## What is on your Mac

- Mail, drafts and settings are in `~/Library/Application Support/Bloodmail`. They are not encrypted by Bloodmail. FileVault, in System Settings, encrypts everything on the Mac.
- Passwords and sign-in tokens are in the Mac's keychain.
- Removing an account deletes its mail and its password from the Mac. The mail stays with your provider.

## What you send us

Nothing by itself. GitHub counts how often each file is downloaded, and we keep those daily totals. They are numbers, with nothing about who. Report a Bug opens a page on GitHub with the versions of Bloodmail and macOS filled in, and nothing from your mail. You see all of it before it is sent, and what you post there is public.

## Mail that tries things

Scripts in mail never run, nothing it loads can store cookies, and a web page can't be opened inside Bloodmail.
