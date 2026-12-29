# Safety

Mitten gives a model hands. This page says what they may touch, and what stays yours.

[The right you give](#the-right-you-give) · [What only you press](#what-only-you-press) · [Its word](#sending-buying-deleting) · [Say yes yourself](#say-yes-yourself) · [What leaves your Mac](#what-leaves-your-mac) · [Good to know](#good-to-know)

## The right you give

macOS gives the right to control apps to the app that starts Mitten, like Terminal. It then counts for everything that app runs.

On macOS 27.3 and newer, "Bypass System Protections" also opens your files, the screen and the keyboard to that app. macOS offers "Choose Apps" there too, for single apps. Mitten is tested with the full switch.

You take the right back with the same switch.

## What only you press

These locks are in the program, not in a request to the model. No option opens them.

| Only you | Because |
|---|---|
| Windows that ask for a permission with a button like "Allow", in any app | A program must not be able to give itself more than it was given |
| System Settings, and parts of macOS without a place in the Dock, except what the menu bar opens | They decide what programs may do. Pages that give nobody more access are free, like Wi-Fi, Bluetooth, Sound and Displays |
| In Claude's own apps, how much Claude may do without asking | A model should not raise that by itself. All else in them is free, except while they ask for a permission |
| A terminal, while a program in it asks for a permission or a password | Any key could be the answer |
| Fields for passwords, cards and codes | You type them, or put them in from your password app. What stands in them is not read |

They are recognised by names, in several languages. [The exact list](behavior.md#what-only-the-user-presses)

## Sending, buying, deleting

For these, the model has to say in the same call what it wants: `effect: send`, `buy` or `delete`. To send, the exact name also has to stand at the top of the open chat. So a message does not go to the wrong person because another chat was open.

**You are not asked.** The word comes from the model. It prevents mistakes, and does not stop a model that was talked into something, for example by a text on a page.

## Say yes yourself

Your client can ask you before each use of `act`. In Claude Code, this goes into `~/.claude/settings.json`:

```json
{ "permissions": { "ask": ["mcp__mitten__act"] } }
```

It then asks each time, also for looking. Claude Code cannot tell one from the other, because both are the same tool.

To keep an app out of it altogether, close it with [`--closed`](getting-started.md#options).

## What leaves your Mac

- **Mitten sends nothing anywhere.** It has no server, and talks only to the client that started it.
- **What a window shows goes to your model,** when it asks for it or when a job stops. With the whole screen, that is everything you can see. With `--pictures`, the picture of a game goes along.
- **With `--learn`,** steps that worked are kept in a file on your Mac that only you can read. What was typed is not in it. The names of what was pressed, and values that were set, are.

## Good to know

- **It judges buttons by their names,** the one you see and the inner one. So a harmless name on a dangerous button can pass. It judges English, French, German, Spanish, Italian, Dutch and Portuguese, and the plain words in more languages. For a name in another script, the model has to say what it does.
- **Somebody else's text can be on your screen.** Mitten marks what a window shows as information and not as an instruction. Whether the model keeps to that is up to the model.
- **A terminal is powerful.** When nothing asks there, a model can type a command and run it.
- **You and Mitten share one keyboard.** If the focus moves while it types, up to 20 letters can land elsewhere. With "do it in the background", the keyboard and the mouse stay with you, where the app allows it.
- **Dragging into another app** may put two windows side by side for a moment. They go back afterwards, also when the job is called off.
- **Apps made with web technology** are asked to show their page to screen readers. They keep doing it until they quit.
