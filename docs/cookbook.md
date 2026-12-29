# Cookbook

Calls for everyday jobs. You do not need them to use Mitten: Claude writes them when you ask. They are for you if you write instructions for a model, build something with Mitten, or want to know what it can do.

The apps are invented. The names in a call are the names in the window, so yours will differ.

[Looking](#looking) · [Music](#music) · [Messages](#messages) · [Writing](#writing) · [Forms](#forms) · [Menu bar](#menu-bar) · [Windows](#windows) · [Games](#games) · [Longer jobs](#longer-jobs) · [Four habits](#four-habits) · [When it stops](#when-it-stops) · [All parts of a step](#all-parts-of-a-step)

## Looking

Looking changes nothing. `steps` is always there, and empty for a look.

**The whole screen**

```json
{ "steps": [] }
```

**Where does it say invoice?** Only these places come back, which is short.

```json
{ "app": "Ledger", "steps": [], "find": "invoice" }
```

**The whole text of a window, with its tables.** `"show": "changes"` tells only what is new since the last look.

```json
{ "app": "Ledger", "steps": [], "show": "all" }
```

**A long list to its end.** It scrolls and puts the pieces together.

```json
{ "app": "Tunes", "steps": [{ "collect": "Road trip" }] }
```

## Music

**Play an artist.** `when` waits for the new page, so that the Shuffle of the old one is not pressed.

```json
{
  "app": "Tunes",
  "steps": [
    { "type": "Quiet Kettles", "into": "Search" },
    { "key": "return" },
    { "press": "Shuffle", "when": "Quiet Kettles" }
  ],
  "done_when": "Pause"
}
```

**Pause, while you work in another app**

```json
{ "app": "Tunes", "steps": [{ "menu": ["Playback", "Pause"] }], "behind": true }
```

**Turn it down**

```json
{ "app": "Tunes", "steps": [{ "set": "Volume", "to": "40%" }] }
```

**Put two songs into the queue.** `$` stands for each word of the list.

```json
{
  "app": "Tunes",
  "steps": [
    { "each": ["Slow Boil", "Second Cup"], "do": [{ "right_press": "$" }, { "press": "Add to Queue" }] }
  ]
}
```

## Messages

**Send.** The chat is opened first. `when` has to be the whole name at the top of the chat, or nothing is sent.

```json
{
  "app": "Chatter",
  "steps": [
    { "press": "Anna", "in": "Chats" },
    { "type": "I'm ten minutes late", "into": "Message", "when": "Anna" },
    { "press": "Send", "when": "Anna", "effect": "send" }
  ]
}
```

**Only a draft.** The answer says what stands in the field then, and you send it yourself.

```json
{
  "app": "Chatter",
  "steps": [{ "type": "Shall we meet at six?\nI can bring soup.", "into": "Message" }]
}
```

**With a photo**

```json
{
  "app": "Chatter",
  "steps": [
    { "file": "/Users/you/Pictures/beach.jpg", "into": "Message" },
    { "press": "Send", "when": "Anna", "effect": "send" }
  ]
}
```

## Writing

**A line at the end of a note.** `over` says what happens to the text that is there. A field without a name is called by its kind, like `textarea`.

```json
{ "app": "Jotter", "steps": [{ "type": "\nBuy milk", "into": "textarea", "over": "add" }] }
```

**From one app into another.** What you had copied before comes back afterwards.

```json
{
  "app": "Ledger",
  "steps": [
    { "press": "Copy link" },
    { "app": "Jotter", "key": "cmd+v", "in": "textarea" }
  ]
}
```

**Drag a file into another app.** `done_when` is looked for in the app where it goes.

```json
{ "app": "Finder", "steps": [{ "drag": "beach.jpg", "to": "Drop files here", "to_app": "Google Chrome" }], "done_when": "beach.jpg" }
```

**A shortcut that only this app has.** It needs `effect`, because each app does something else with such keys.

```json
{ "app": "Jotter", "steps": [{ "key": "cmd+option+1", "effect": "none" }] }
```

## Forms

**Search for a trip.** The `if` closes a cookie question if there is one.

```json
{
  "app": "Google Chrome",
  "steps": [
    { "if": "cookies", "then": [{ "press": "Only necessary" }] },
    { "type": "Lisbon", "into": "Where to" },
    { "set": "Departure", "to": "2027-03-14" },
    { "set": "Travelers", "to": "2" },
    { "set": "Direct only", "to": "on" },
    { "press": "Find trips" }
  ],
  "done_when": "results"
}
```

**Sign in.** Your password app opens, and you confirm there. Mitten does not see the password.

```json
{
  "app": "Google Chrome",
  "steps": [{ "fill": "Password", "seconds": 120 }, { "press": "Sign in" }]
}
```

## Menu bar

**What notifications are there?** What an icon opens is closed again when the job is over. It stays open when opening it was all.

```json
{ "steps": [{ "icon": "Clock" }], "show": "all" }
```

**Dismiss one.** `action` is something that the app offers besides a press.

```json
{ "steps": [{ "icon": "Clock" }, { "press": "Team lunch", "action": "Close" }] }
```

## Windows

**Two apps next to each other**

```json
{ "app": "Jotter", "steps": [{ "window": "left" }, { "app": "Ledger", "window": "right" }] }
```

## Games

**Walk to the right for two seconds.** Letters and held keys only work in a window that draws itself. `effect` says that the letter answers nothing.

```json
{ "app": "Kettle Quest", "steps": [{ "key": "d", "seconds": 2, "effect": "none" }] }
```

## Longer jobs

**Export, and wait for it.** Up to 600 seconds for one step, and 10 minutes for the whole job.

```json
{
  "app": "Cutter",
  "steps": [
    { "menu": ["File", "Export Movie"] },
    { "wait": "Export finished", "seconds": 540 }
  ]
}
```

**Delete something.** The word is needed for the button that deletes, not for the menu before it.

```json
{
  "app": "Jotter",
  "steps": [{ "right_press": "Old draft" }, { "press": "Delete", "effect": "delete" }]
}
```

## Four habits

1. **The whole job in one call.** Each turn of the model takes about 3 seconds, a step much less.
2. **`done_when` whenever something starts or opens.** Take a text that is only there when it worked. Without it, the answer says "Not checked".
3. **`when` for the step after a search or a new page.**
4. **`in` when a name is there twice.** It is the name of the part of the window, like a sidebar.

## When it stops

The answer says why, and what the window shows. The steps before are done, so go on from there.

| It says | Do this |
|---|---|
| `"..." is not there` | Take a name from what the window shows |
| `2 fit "..." equally well` | The number from the list, like `#2`, in the very next call. Or more of the name, or `in` |
| `it was dragged, but nothing changed in ...` | Look first, then use `file` with `into`, or copy and paste |
| `there is text in it already` | `over`: `replace` or `add` |
| `it looks like send`, `buy` or `delete` | `effect`, if the user asked for exactly that |
| `for something like this, the whole name is needed` | Write the name as it stands on the button |
| `"..." is a field` | `type` with `into`, not `press` |
| `all steps are done and confirmed, but "..." is not there` | Look once, as the answer says. It may only need longer, or the text was wrong |
| `This step may have done something already` | Look first |
| `only the user presses something there` | Tell the user what it asks |

## All parts of a step

A step has exactly one of these:

| Part | What it does |
|---|---|
| `press` | Presses a button, link, row, tab or switch |
| `type`, `into` | Types into a field. `\n` is a new line, and sends nothing |
| `key` | Any key and shortcut, like `return`, `tab` or `cmd+shift+s` |
| `menu` | Chooses from the menu bar, like `["Playback", "Pause"]`. Works in the background |
| `set`, `to` | A slider to `40%`, a switch to `on`, a list to one of its names, a date, a color like `#ff8800` |
| `right_press` | Opens the menu of something. Then `press` what is in it |
| `scroll` | `down`, `up`, `left` or `right`, half a page. Most things can be pressed without it |
| `drag`, `to` | Drags something by name onto something else, with `to_app` into another app. It borrows your mouse for a moment |
| `press_at` | Clicks at a place, like `[400, 300]`, for what has no name |
| `icon` | Opens an icon of the menu bar, also of other apps. The next steps are in what it opened. `Clock` has the notifications |
| `window` | `left`, `right`, `top`, `bottom`, `fill`, `center`, `full_screen`, `minimize`, `restore`, `close`, `front` |
| `file`, `into` | Puts a file into a field. The path has to be whole |
| `fill` | Opens the password app of the user for a field, and waits for their finger |
| `collect` | Reads a long list to its end |
| `wait`, `gone` | Waits until a text is there, or gone |
| `draw` | A line with the mouse along places, like `[[100, 200], [150, 260]]`. Needs `effect`: `none` |
| `if`, `then`, `else` | Does one or the other. Of the parts below, it only takes `app` |
| `each`, `do` | The same steps for each word of a list. It takes none of the parts below |

And these can be added:

| Part | What it does | With |
|---|---|---|
| `when` | A text that has to be on the screen first | Any step |
| `in` | The part of the window to look in. For `key` the field, for `window` a word of its title | Steps that look for something |
| `app` | Goes on in another app from here | Any step |
| `effect` | `send`, `buy`, `delete` or `none`. Needed for [what looks like it](behavior.md#what-needs-a-word) | Any step |
| `how` | `click`, `double`, `triple`, `right`, `hold`, `hover`, or with `cmd`, `shift`, `option` | `press`, `press_at` |
| `action` | Something else that the app offers for it, like `Close` | `press`, without `how` |
| `over` | `replace` or `add`, when there is text in it | `type` |
| `times` | How often, from 1 to 20. With `how: hold` the seconds | `key`, `scroll`, `hold` |
| `to_app` | The app in which `to` lies | `drag` |
| `seconds` | How long it waits, from 1 to 600. For `key` how long it is held, up to 10 | `wait`, `gone`, `fill`, `key` |

For the whole call: `app`, `steps`, `done_when`, `show` (`short`, `all` or `changes`), `find` and `behind`. A call has at most 100 steps, and 400 with `each`.
