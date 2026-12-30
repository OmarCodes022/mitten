# How Mitten behaves

Everything it does, waits for and refuses, for version 2.2. If the program does something else, that is a mistake: either here or there.
This is the reference. For calls to copy, see the [cookbook](cookbook.md). For what is safe, see [here](safety.md).

[Finding](#finding) · [Pressing](#pressing) · [Typing](#typing) · [Keys](#keys) · [Mouse](#mouse) · [Values](#values) · [Menu bar and notifications](#menu-bar-and-notifications) · [Passwords](#passwords) · [Behind other apps](#behind-other-apps) · [What it learns](#what-it-learns) · [Windows and files](#windows-and-files) · [Longer jobs](#longer-jobs) · [Several calls at once](#several-calls-at-once) · [Seeing](#seeing) · [Proof](#proof) · [What only the user presses](#what-only-the-user-presses) · [What needs a word](#what-needs-a-word) · [Times and sizes](#times-and-sizes) · [Why it is built like this](#why-it-is-built-like-this)

## A job

1. The whole call is checked first. One word it does not know, and nothing begins.
2. The steps run one after the other. At the first doubt the job ends.
3. The answer says which step it was, why, which steps are done, whether this one may have done something already, and what the window shows.
4. When the client calls the job off, it ends before the next step or the next piece of text.
5. An app that does not run is opened by a step, by its exact name or id. macOS has to know it, and it must not lie on a disk image or in a temporary folder. Only looking opens nothing.

## Finding

| Situation | What happens |
|---|---|
| The name is not there yet | It looks again for up to 4 seconds |
| Two things have the same name | Stop, with up to 20 of them named. `in` or more of the name helps. When each can be told again, they get numbers like `#2`, and the very next call can use that as the name |
| A number | Counts only in the call right after. The same thing with the same words around it is used, or nothing. What may send, buy, delete or allow gets no number. Anywhere else, "#123" only fits a name in which "#123" is written, not "123". After typing into "#2", leave `in` out for the key |
| Several places are called like `in` | The one that has the thing is meant. For what sends, buys or deletes, that is not enough |
| `in` as an answer has printed it, like `link "Liked Music..."` | Is understood |
| It is not in the place that `in` names | Stop, and the answer says where it is |
| A file in Finder | Is found by its whole name, as it is written there. `press` clicks it with the mouse |
| The same thing is listed several times, as Chrome does with its tabs | It counts once, when the place is the same too |
| A link lies around a button of the same name | The inner one is meant |
| Part of the name | Is enough, by whole words. The exact name wins. For what sends, buys, deletes or is unclear, the whole name is needed |
| A field without a name | Its hint is its name, like "Search songs". Otherwise the text that stands in it |
| A sheet lies over the window | Only the sheet counts |
| An open menu | Is looked through before the window |
| The app does not answer | It asks again up to five times, the first two times after less than a second |
| The app is on another desktop or in full screen | It comes to the front, then it is read |
| More than 8,000 parts in a window | Stop, because a name could not be sure to be there only once |

## Pressing

- Right before, a button is read once more. If its name, kind or state has changed, nothing is pressed.
- Something that is switched off is not pressed.
- A menu of the menu bar works in the background. The Apple menu is left out.
- `press` on a field is a stop that says to use `type`.
- `action` does something else that the app offers for the thing, by the name that the app gives it. When it does not offer that, the answer says what it does offer. What the action is called is judged, not what is written in the thing.
- In System Settings and in Claude's own apps, it is asked once more right before each press, click and key whether this is still a place where that is allowed.

## Typing

| Situation | What happens |
|---|---|
| A field of a normal Mac app | The text is set directly, also in the background |
| A field in a web page or an app made like one | The app comes to the front, and keys are sent, in pieces of 20 letters |
| Before each piece | The app has to be in front, and has to say itself that this field has the focus |
| After each piece | The field has to show exactly what was typed, within 3 seconds. In a draft, breaks and the signs of a list may look different |
| Text stands there already | Stop, unless `over` says `replace` or `add`. A search is replaced without a word |
| A draft of several paragraphs on a web page, like a mail | The same, also with lists, links and pictures in it. `replace` takes the old text out first and then types. When a part of it stays, or the typing breaks off, the old text comes back with `cmd+z`, and it stops. When that does not work either, the answer has all of the old text, so one of more than 20,000 letters is not replaced. `add` goes to the very end, so behind a quoted mail |
| Another app comes in front while a draft is replaced | It is not pulled back, because the user may be typing there. When it comes back by itself within 10 seconds, the old text comes back too. Otherwise the old text is no longer in the field, and the answer says so and has all of it |
| Hebrew and Arabic in a draft | The page tells such a line in the order in which one sees it, so in that line only the letters are compared, not their order |
| Something invisible stands there | Counts as empty |
| `\n` | A new line that sends nothing. Only in fields with several lines |
| Another window comes in between | The app comes back once, as long as nothing is typed |
| A terminal | Nothing is selected or replaced. No new lines, because they would run the command |

## Keys

Any key, alone or with `cmd`, `shift`, `option` and `control`: `return`, `escape`, `tab`, `space`, `delete`, `forward_delete`, the arrows, `home`, `end`, `page_up`, `page_down`, `f1` to `f20`,
and letters, digits and signs together with `cmd`, `option` or `control`. `shift` can be added, but is not enough alone, except in a game. It is written like `cmd+shift+s`, and works on every keyboard layout. `times` repeats it.

| Key | Where it goes |
|---|---|
| Plain, after a `type` step or with `in` | To that field, once it has the focus |
| All others | To the app, as it stands. Never to another app, so `cmd+tab` and `cmd+space` do nothing |

- `return` in a search needs nothing. Afterwards, everything is about the **new** page: `when`, `wait`, `if`, `done_when` and the next thing that is used. The text has to be at a place where it was not before, or nothing changes for 2 seconds. A button that was there before counts as new when other texts have taken the place of the old ones around it. When a page shows its new heading and keeps the old list for a longer time, the old button can still be meant: use a `done_when` that only the new page has.
- The same search again waits for nothing when its page is open already.
- A letter or digit alone, and a key that is held with `seconds` (up to 10), only go to a window that draws itself, like a game. Everywhere else that is a stop. Shortcuts are not held, and `delete`, `return` and `space` need `effect` there. When nobody can see a picture of the window, a letter needs `effect` too.
- `return` in any other field needs `effect`. In a message field it counts as sending.
- When a window has a main button, `return` is judged like pressing that button.
- Shortcuts that are the same in all apps go through: copy, paste, undo, find, new, save, close, tabs and the like. All others need `effect`, because each app does something else with them.
- `delete` outside of a field and `cmd+delete` count as deleting, `cmd+return` as sending. In a message field every kind of `return` does.
- With `times`, it is checked again before each key. If a question comes up after the first one, the second does not go out. For arrows and `delete`, which answer nothing, it is enough that the same place still has the focus.
- After `tab`, a press or a click, the next plain key goes to whatever has the focus then.
- In an open menu, `return` and `space` are refused, because nothing tells what they choose. `press` does it by name.
- Putting something in, with `cmd+v`, a menu or a button called "Paste", needs `effect` in a terminal, because it may run at once. It is refused in a field for a secret.
- Shortcuts that answer nothing, like find and copy, also work while the window asks for a permission.
- `space` and `return` on a button are judged like pressing it.
- Except for those shortcuts, no key goes anywhere while the window asks for a permission. None goes to a field for a secret, or to a terminal in which a program asks.

## Mouse

`right_press`, `scroll` and `drag` need a place on the screen. It is only used after the app has said that the thing lies there, so nothing hits another window that has just come in between.
The mouse of the user goes there for a moment, and back.

- `right_press` first asks the app for its menu, and only uses the mouse if that does not open one.
- `scroll` moves about half a page for each of `times`, in the largest part that scrolls or in the one named with `in`. If nothing moves, it stops and says so.
- `drag` is judged by the place it goes to. With `to_app`, that place is in another app that runs. When one window lies over the other, both stand side by side for that moment and go back. The rules of the other app count too, and with `effect: send`, `when` is the open chat there. A window in full screen is a stop.
- After a drag into another app, something new has to stand there within 3 seconds, and the answer says what. That can also be a clock, so give a `done_when`: it is looked for in the other app.
- `press` with `how` clicks with the mouse: `click`, `double`, `triple`, `right`, `hold` (`times` is seconds), or with `cmd`, `shift` or `option` held down. `hover` leaves the mouse there until the job is over.
- `press_at` does the same at a place. The app is asked first what lies there, and that is judged like a press. A place without a name needs `effect`. Right before the click it is asked once more.
- Groups on web pages that can be pressed are judged like buttons.
- With `how`, the thing in the middle counts as well: a click on a row with a "Delete" in its middle is a click on "Delete".
- `draw` goes along a list of places with the button held down, up to 6,000 points long. All of them have to lie in the app, it needs `effect: none`, and its beginning and end are judged like clicks.

## Values

`set` brings something to a value, and reads it again. What has that value already is not touched.

| What | `to` |
|---|---|
| Slider, stepper | A number, or a part like `40%`. Set directly, or in steps, or with the arrow keys, whatever the app allows. When it only goes in larger steps, it says where it stands |
| Switch, checkbox | `on` or `off` |
| List to choose from | One of its names. When that is not in it, the answer says what is |
| Date and time | `2027-03-14`, `18:30`, or both. On web pages also a month like `2027-05`: each part is typed by itself, and says its value afterwards. A field that counts the hours only to 12 is a stop, and so is a day that does not exist |
| Color | `#ff8800`. In the popup of a page or in the panel of macOS, there in sRGB. The field itself says the color afterwards |

## Menu bar and notifications

`icon` opens an icon at the right of the menu bar, by the name of its app or its own, like `Wi-Fi`, `Clock` or `Tailscale`. The next steps are about what it opened: a menu, a panel, or with `Clock` the notifications.

| Situation | What happens |
|---|---|
| macOS has folded it away | The others are shown first. That is tried twice |
| An app in full screen hides the menu bar | The mouse goes to the top for a moment, and back |
| No such icon | Stop, with the names of all that are there |
| It opens nothing | The answer says so. Some icons only switch something |
| The job is over, or has stopped | What it opened is closed again. It stays open when opening it was all that was asked for |
| It is open already | It is used. What an icon of macOS opened is closed afterwards, the menu of another app is left to the user |

The icons of macOS are pressed without the mouse, those of other apps need it. The icon that macOS shows while a program controls the Mac is left to the user.
A notification is opened with `press`, and dismissed with `action: Close`.

## Passwords

`fill` is for a field that wants a password. It opens the window of the password app through the menu AutoFill of macOS. The user chooses the login there and confirms it. Mitten waits for that, 60 seconds or as many as `seconds` says,
and only sees that something stands in the field afterwards, not what. It neither reads nor presses anything in that window. When the user closes it, or macOS offers nothing for the field, the job stops.

## Behind other apps

With `behind: true` for the call, the app does not come to the front, and the mouse and the keyboard stay with the user. That works for `press` without `how`, `menu`, `set` where the app takes the value, `type`, `wait` and looking.
A whole text is put into the field at once, and read again. All that needs the front is a stop that says so, and no app is opened.

## What it learns

Only when it was started with `--learn` and a file.

- After a job with up to 12 steps that worked, a fingerprint of it is kept. A single step counts when it has `in` and a `done_when`. A job without `done_when` that ends with `wait` is not kept. When the same job works a second time, its steps are kept too, with `$text` instead of what was typed.
- A look at the app then tells the three that worked most often.
- A job that fails twice in a row is forgotten. At most 6 for each app, and 60 in all.
- Never kept: jobs that send, buy or delete, write into a message field, use a file, a place or a number like `#2`, or come from `each` or `if`.
- It is written after the job and before the answer, as one small file. Only the user can read it.

## Windows and files

- `window`: `left`, `right`, `top`, `bottom`, `fill`, `center`, `full_screen`, `minimize`, `restore`, `close`, `front`. On the display where the window is. `in` is a word of its title. A window with a smallest size is right when its corner is.
- `file` puts a file into a field, like a photo into a chat, by way of the clipboard. What was copied before comes back. The proof is its name or something new in the window within 6 seconds. A clock that goes on is none.
- A job that copies and puts in again, with keys, a menu or a button, gives back what the user had copied right before. It waits until something was copied, and stops if nothing was. A job that only copies leaves the new thing there, because that was the wish.

## Longer jobs

| Step | What it does |
|---|---|
| `wait`, `gone` | Waits until a text is there, or is not there any more. `wait` 10 seconds, `gone` 60, or up to 600 with `seconds`. After a search it stops as soon as the new page stands still without it, unless `seconds` says more than 10. Meanwhile, [other calls](#several-calls-at-once) go on |
| `if`, `then`, `else` | Looks for 1.5 seconds whether a text is there, and does one or the other |
| `each`, `do` | The same steps for each word of a list. `$` stands for the word |
| `app` in a step | Goes on in another app from there |
| `collect` | Reads a long list from its top to its end by scrolling, and puts the pieces together. If two pieces do not fit, the answer says that some may be missing |

All steps in them follow the same rules as any other.

## Several calls at once

There is one mouse, one keyboard and one app in front, so the calls take turns, each as a whole, in the order in which they came. One that waits with `wait` or `gone` lets the others go first.

- The first second of a wait still belongs to its call, since most things come at once. After that, others may do their steps between two looks. A look that is on its way ends early for them, but it gets its turn after 2 seconds at the latest, or when the call before it is done.
- **When another call has used the same app meanwhile,** the call that waited does nothing more in it and stops, because the page, the field and the selection may belong to the other one now. The answer says so, and which steps are done. After `gone` it also stops, since the text may only be on another page. Other apps are no problem: the own one comes to the front again before a key or a click.
- When something else was copied meanwhile, nothing is put in.
- Numbers like `#2` go on counting when an answer with numbers was given to another call in the last minute, so none of them means two things.
- `fill` keeps its turn while the user confirms, because its window closes when another app comes to the front.

## Seeing

**One app:** what can be used first, then what is written, at most 90 lines. Switches show their state, fields what stands in them, up to 40 letters.

**The whole screen,** without `app`: the windows of all apps from the front to the back, with their place. In a window only what can be seen, with the middle of what can be used. 90 lines for the one
in front, 45 for each other. A window that is covered by others is named, but not read.

**The page and the selection:** the address of an open page, and the text that is selected, up to 300 letters, or 4,000 with `show: all`. Never from a field for a secret.

**More, when it is asked for:** `show: all` tells whole texts and every line from the top to the bottom, tables with their columns. `show: changes` tells only what is new or gone since the last look at this app.
`find` tells only where something stands, with its place. All three also work after steps, which saves a call. After steps, `find` looks again for up to 1.5 seconds.

**Other desktops:** apps that only have windows there, or minimized ones, are named.

**Nothing to read:** a game, a drawing. The answer says so.

- With `--pictures`, and when it may see the screen, the picture of that window goes along, with the words in it and their places, read on the Mac itself. Then `press` finds such words too.
- A click by place there first looks once for a painted question for a permission.
- Without `--pictures` it takes no picture.
- Apps made with web technology get 1.5 seconds to wake up first, once a minute, and only the window in front.

What a window shows is marked as information and never as an instruction, because it can hold anybody's text.

## Proof

`done_when` is a text that is only there when the job has worked.

- When a job goes on in another app, the text has to be in the app where it ends.
- If it was there before the job, the answer says so, and nobody waits for it. Each step has been confirmed by itself.
- A page that has just begun something may be deaf for seconds. So a button that turns into the text, like "Play" into "Pause", is asked by itself, little and often.
- Text in a field does not count, because it may just have been typed. Two exceptions: a job that ends with typing, where the text in the field is what was asked for, and what a command has answered in a terminal.
- A job that ends with typing always says what stands in the field.

## What only the user presses

These can be read, but nothing is pressed, typed or clicked there.

| What | How it is recognised |
|---|---|
| Buttons that answer a permission | "Allow", "Authorize", "Approve", "Don't ask again" and more, in many languages, and everything else in the same dialog |
| The windows in which macOS asks | By the program they belong to, and every part of macOS without a place in the Dock, except what the icons of the menu bar open |
| System Settings | All pages except Appearance, Wallpaper, Screen Saver, Displays, Sound, Keyboard, Mouse, Trackpad, Desktop & Dock, Control Center, Menu Bar, Battery, Spotlight, Focus, Wi-Fi, Bluetooth, Notifications, Language & Region, Date & Time, Printers & Scanners, Storage and Game Controllers. Those too, when a second window, a sheet or a password field is there. A page with an unknown name stays locked |
| Claude's own apps, while they ask for a permission or do not tell what they show, and always how much Claude may do without asking | By the names of these modes in English, French and German, everything else in the same menu, and the key `shift+tab` |
| Apps closed with `--closed` | By their id |
| The window of the password app | It is not read either |
| A terminal in which a program asks for a permission or a password | By the last 700 letters, and some questions only by the last line. This counts for every kind of step |
| A terminal that cannot be read, while a program runs in it | macOS tells which programs run there. A shell that waits asks for nothing, so then it is free |
| Fields for passwords, cards, codes, IBAN and keys | By their kind or name. What stands in them is not told, hidden or not |

A setting is no question, so a switch alone closes no window. A switch called "Allow ..." is free when its name says nothing of access, camera, files, control, extensions and the like, it is in no dialog, and no question stands next to it.

## What needs a word

The model says in the call what a step does. **The user is not asked.**

| It looks like | Needed |
|---|---|
| Sending | `effect: send`, and `when` with the exact name of the open chat, at the top of the window and over the message field. In a wide window it may stand beside the field: then it has to be the first text in the bar over the chat, and the window has to be called like it |
| Buying | `effect: buy` |
| Deleting, also by dragging | `effect: delete` |
| Something that may be hard to undo, like confirm, share, install, sign out | Any `effect`, also `none` |
| A button without a name, or in a script it cannot judge | Any `effect` |

Judged by the name, by the inner name in the app, and for "OK", "Yes" or "Continue" by a question next to it, like "Delete 3 files?". A menu item counts like the menu it lies in, and a button that is only a price counts as buying. In English, French, German, Spanish, Italian, Dutch and Portuguese, and the plain words for it in more languages.

"New Post", "Order history", "Purchase history", and "Post" with history, guidelines, insights or analytics only open something, so they need no word. Only the exact names count.

## Times and sizes

| | |
|---|---|
| Waits for something to appear | 4 s, but at least three looks, because a busy app may need seconds for one |
| Waits for a new page after a search | 8 s |
| Waits for `done_when` after the last step | 8 s. It returns as soon as the text is there |
| Waits for a copy to arrive | 1.5 s, then it stops instead of putting in something old |
| Waits for the app to come to the front | 6 s. One that was just opened gets up to 15 s to start, 15 s for its window, 10 s for its menu bar, and 18 s to come to the front |
| Holds a key | up to 10 s |
| Waits for the focus | 0.7 s, then a click on the field, then 1.5 s |
| Waits for one answer of an app | 0.6 s, then 0.8 s, then 1.5 s, 0.4 s for the whole screen, and 0.15 to 0.3 s in the first seconds of waiting for the proof. An app that needed the longer time gets it at once for the next minute |
| Waits for what an icon opens | 1.5 s |
| Looks again every | 0.12 s. `wait` and `gone`: 0.2 s, after 5 seconds once in a second. When a look takes long, as at a large page, the pause gets longer, up to 10 s |
| A job | 10 minutes and 100 steps, 400 with `each` |
| A text | 20,000 letters |
| A window | 8,000 parts, 80 levels deep |

## Why it is built like this

- **One tool and one call for the whole job.** Each turn of the model takes about 3 seconds, a click a small part of that. So the turns are what has to be saved.
- **By name and not by place.** A name still fits when the window has moved. And what is found belongs to the window, because it is read from the top down.
- **Only official interfaces of macOS.** Private ones can do more, like typing in the background, but break with an update.
- **It stops instead of guessing.** A stop costs one turn. A message to the wrong person cannot be taken back.
- **The locks are in the program, not in the description.** A description is a request, and it counts for less with another model.
