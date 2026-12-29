# Getting started

[Install](../README.md#install) Mitten first. This page is about the minutes after that.

[The first job](#the-first-job) · [When it does not work](#when-it-does-not-work) · [Options](#options) · [Update](#update)

## The first job

You do not write calls yourself. You ask in your own words, and Claude writes them. Try these three, one after the other:

1. **"What is on my screen?"** Nothing is touched. It shows that Mitten may see your apps.
2. **"Open TextEdit, make a new document, and write three things to pack for the beach."** You see it type.
3. **"Put that window on the left half."**

Claude Code may ask whether it may use `act`. That question comes from Claude Code, not from Mitten.

Two habits help:

- **Name the app** when you have several that could be meant.
- **Say the whole job at once.** "Play some Quiet Kettles" is one call. "Open Tunes", then "search", then "play" are three.

## When it does not work

| What you see | What to do |
|---|---|
| "macOS does not let this program control apps", or "see apps" | Turn on the app that *starts* Mitten in [System Settings](../README.md#install), then quit it and open it again. With Claude Code in Terminal, that is Terminal |
| Claude does not know `act` | `claude mcp list` shows whether Mitten is connected. After adding it, start a new session |
| `mitten: "..." is not known`, and it ends | An option is written wrong. See [Options](#options) |
| "Nothing in it can be read, as in a game or a drawing" | The window tells nothing to screen readers. `--pictures` helps there |
| "... fit equally well" | Several things have the same name. Claude often gets a number for each and can choose. Or say which one you mean, like "the one in the sidebar" |
| "... can be read, but only the user presses something there" | This is one of the [places that are yours](safety.md#what-only-you-press) |
| It is slow in one app | That app is busy. Mitten waits for it, so give it a moment |

The answer always says which steps are done, so Claude can go on from there. You do not have to start again.

## Options

They stand after the path when you add Mitten:

```bash
claude mcp remove --scope user mitten
claude mcp add --scope user mitten -- ~/.local/bin/mitten --learn "$HOME/.mitten.json"
```

| Option | What it does |
|---|---|
| `--learn <file>` | Keeps jobs that have worked twice, without what was typed, so that the next one needs fewer looks. The path has to be whole, and the folder has to exist. [What is kept](behavior.md#what-it-learns) |
| `--pictures` | For a window that tells nothing, like a game: takes its picture, reads the words in it on your Mac, and gives both to the model. The app that starts Mitten needs the right for Screen & System Audio Recording |
| `--closed <bundle id>` | Closes an app to Mitten. It counts for all ids that begin like this, and you can repeat it |

## Update

Quit the client first, then:

```bash
curl -fsSLO https://github.com/OmarCodes022/mitten/releases/latest/download/mitten.zip && unzip -o mitten.zip mitten && mv mitten ~/.local/bin/ && rm mitten.zip
```

Next: the [cookbook](cookbook.md), or [what is safe](safety.md).
