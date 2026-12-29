# Contributing

Report a bug or suggest something in [issues](https://github.com/sharibkabani/bloodmail/issues). For a larger change, open one first so we can agree on it. [ROADMAP.md](ROADMAP.md) says what is planned.

[Build from source](README.md#build-from-source) says how to build the app.

## Tests

```bash
blood test *_tests.blood
```

Before every install, go through [test/DAILY.md](test/DAILY.md) by hand.

`sh test/mac/run.sh` clicks every kind of link in the message view, searches it, writes a message with real keys and pastes, and connects to a dozen real mail servers without signing in. `test/server/run.sh` starts a throwaway mail server in Docker, and `blood run bloodmail.live.main` then plays two people writing to each other through it. `blood run bloodmail.demo.main -- OUT_DIR` draws every screen to a file, except the message itself, which only WebKit can draw.

## Releasing

Raise the version in `package.blood` and `settings.blood`, say what is new in `CHANGELOG.md`, commit, push, and run `sh scripts/release.sh`. It builds for both kinds of Mac, has Apple notarize the result, signs the update and publishes it. `REHEARSE=1` stops before Apple and GitHub.
