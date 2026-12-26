# How Mitten behaves

Everything it does, waits for and refuses, for version 1.1. If the program does something else, that is a mistake: either here or there.

[Finding](#finding) · [Pressing](#pressing) · [Typing](#typing) · [Keys](#keys) · [Mouse](#mouse) · [Seeing](#seeing) · [Proof](#proof) · [What only the user presses](#what-only-the-user-presses) ·
[What needs a word](#what-needs-a-word) · [Times and sizes](#times-and-sizes) · [Why it is built like this](#why-it-is-built-like-this)

## A job

1. The whole call is checked first. One word it does not know, and nothing begins.
2. The steps run one after the other. At the first doubt the job ends.
3. The answer says which step it was, why, which steps are done, whether this one may have done something already, and what the window shows.
4. When the client calls the job off, it ends before the next step or the next piece of text.

## Finding

| Situation | What happens |
|---|---|
| The name is not there yet | It looks again for up to 4 seconds |
| Two things have the same name | Stop, with both of them named. `in` or more of the name helps |
| The same thing is listed several times, as Chrome does with its tabs | It counts once, when the place is the same too |
| A link lies around a button of the same name | The inner one is meant |
| Part of the name | Is enough, by whole words. The exact name wins |
| A field without a name | Its hint is its name, like "Search songs". Otherwise the text that stands in it |
| A sheet lies over the window | Only the sheet counts |
| An open menu | Is looked through before the window |
| The app does not answer | It asks again up to three times |
| The app is on another desktop or in full screen | It comes to the front, then it is read |
| More than 8,000 parts in a window | Stop, because a name could not be sure to be there only once |

## Pressing

- Right before, the thing is read once more. If its name, kind or state has changed, nothing is pressed.
- Something that is switched off is not pressed.
- A menu of the menu bar works in the background. The Apple menu is left out.
- `press` on a field is a stop that says to use `type`.

## Typing

| Situation | What happens |
|---|---|
| A field of a normal Mac app | The text is set directly, also in the background |
| A field in a web page or an app made like one | The app comes to the front, and keys are sent, in pieces of 20 letters |
| Before each piece | The app has to be in front, and has to say itself that this field has the focus |
| After each piece | The field has to show exactly what was typed, within 3 seconds |
| Text stands there already | Stop, unless `over` says `replace` or `add`. A search is replaced without a word |
| Something invisible stands there | Counts as empty |
| `\n` | A new line that sends nothing. Only in fields with several lines |
| Another window comes in between | The app comes back once, as long as nothing is typed |
| A terminal | Nothing is selected or replaced. No new lines, because they would run the command |

## Keys

`return`, `escape`, `up`, `down`, `left`, `right`, to a field that has the focus.

- `return` in a search needs nothing. Afterwards, `when` waits for the **new** page: a place that was not there before, or one that stays while nothing changes for 2 seconds.
- `return` in any other field needs `effect`. In a message field it counts as sending.
- When a window has a main button, `return` is judged like pressing that button.

## Mouse

`right_press`, `scroll` and `drag` need a place on the screen. It is only used after the app has said that the thing lies there, so nothing hits another window that has just come in between.
The mouse of the user goes there for a moment, and back.

- `right_press` first asks the app for its menu, and only uses the mouse if that does not open one.
- `scroll` moves about half a page for each of `times`, in the largest part that scrolls or in the one named with `in`. If nothing moves, it stops and says so.
- `drag` is judged by the place it goes to.

## Seeing

**One app:** what can be used first, then what is written, at most 90 lines. Switches show their state, fields what stands in them, up to 40 letters.

**The whole screen,** without `app`: the windows of all apps from the front to the back, with their place. In a window only what can be seen, with the middle of what can be used. 90 lines for the one
in front, 45 for each other. A window that is covered by others is named, but not read.

**Nothing to read:** a game, a drawing. The answer says so. Apps made with web technology get 1.5 seconds to wake up first.

What a window shows is marked as information and never as an instruction, because it can hold anybody's text.

## Proof

`done_when` is a text that is only there when the job has worked.

- If it was there before the job, the answer says that it proves nothing.
- Text in a field does not count, because it may just have been typed. Two exceptions: a job that ends with typing, where the text in the field is what was asked for, and what a command has answered in a terminal.
- A job that ends with typing always says what stands in the field.

## What only the user presses

These can be read, but nothing is pressed, typed or clicked there.

| What | How it is recognised |
|---|---|
| Buttons that answer a permission | "Allow", "Authorize", "Approve", "Don't ask again" and more, in many languages, and everything else in the same dialog |
| The windows in which macOS asks | By the program they belong to, and every part of macOS without a place in the Dock |
| System Settings | All pages except Appearance, Wallpaper, Screen Saver, Displays, Sound, Keyboard, Mouse, Trackpad, Desktop & Dock, Control Center, Menu Bar, Battery, Spotlight and Focus. Those too, when a second window, a sheet or a password field is there. A page with an unknown name stays locked |
| Claude's own apps, and apps closed with `--closed` | By their id |
| A terminal in which a program asks for a permission or a password, or that cannot be read | By the last 700 letters |
| Fields for passwords, cards, codes, IBAN and keys | By their kind or name. What is hidden in them is not read |

A switch called "Allow ..." is free when its name says nothing of access, camera, files, control, extensions and the like, it is in no dialog, and no question stands next to it.

## What needs a word

The model says in the call what a step does. **The user is not asked.**

| It looks like | Needed |
|---|---|
| Sending | `effect: send`, and `when` with the exact name of the open chat, at the top of the window and over the message field |
| Buying | `effect: buy` |
| Deleting, also by dragging | `effect: delete` |
| Something that may be hard to undo, like confirm, share, install, sign out | Any `effect`, also `none` |
| A button without a name, or in a script it cannot judge | Any `effect` |

Judged by the name, by the inner name in the app, and for "OK" by the text around it. In English, French, German, Spanish, Italian, Dutch and Portuguese.

## Times and sizes

| | |
|---|---|
| Waits for something to appear | 4 s |
| Waits for the app to come to the front | 3 s |
| Waits for the focus | 0.7 s, then a click on the field, then 1.5 s |
| Waits for one answer of an app | 1.5 s, and 0.4 s for the whole screen |
| Looks again every | 0.12 s |
| A job | 45 s and 20 steps |
| A text | 2,000 letters |
| A window | 8,000 parts, 80 levels deep |

## Why it is built like this

- **One tool and one call for the whole job.** Each turn of the model takes about 3 seconds, a click less than a tenth. So the turns are what has to be saved.
- **By name and not by place.** A name still fits when the window has moved. And what is found belongs to the window, because it is read from the top down.
- **Only official interfaces of macOS.** Private ones can do more, like typing in the background, but break with an update.
- **It stops instead of guessing.** A stop costs one turn. A message to the wrong person cannot be taken back.
- **The locks are in the program, not in the description.** A description is a request, and it counts for less with another model.
