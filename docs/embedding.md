# Mitten in your own app

Mitten is one program without a window. Put it into your app, start it, and it speaks MCP over standard input and output. Hey Claude does it this way.

[Start it](#start-it) · [Talk to it](#talk-to-it) · [Answers](#answers) · [Good to know](#good-to-know)

## Start it

If your app starts an MCP client, name Mitten in its configuration:

```json
{ "mcpServers": { "mitten": { "command": "/path/to/mitten", "args": ["--closed", "com.example.yourapp"] } } }
```

- `--closed` closes your own app to it, so that the model cannot press its buttons. It counts for all ids that begin like this, and you can repeat it. It only adds to the [places that only the user presses](behavior.md#what-only-the-user-presses).
- `--learn /whole/path.json` keeps what has worked. Your app may show that file, and take something out of it: it is read again before each change.
- `--hold-while /whole/path` waits before it sends, buys or deletes, as long as that file is there (30 seconds at most, and a file older than a minute does not count). Make the file while your user talks to you, and "no, wait" comes in time.
- `--pictures` says that the user has agreed to pictures of windows. Without the right of macOS, there is still no picture, and no question comes up.
- An option that it does not know ends it with code 2 and a line on standard error.

**The right to control apps comes from your app,** also when a client in between starts Mitten. Hey Claude works like this. Mitten never asks macOS for it, so your app has to explain it and lead the user there.

## Talk to it

One JSON object in each line. No client library is needed:

```text
{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-06-18","capabilities":{},"clientInfo":{"name":"yourapp","version":"1.0"}}}
{"jsonrpc":"2.0","method":"notifications/initialized"}
{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"act","arguments":{"app":"Tunes","steps":[{"press":"Pause"}]}}}
{"jsonrpc":"2.0","method":"notifications/cancelled","params":{"requestId":2}}
```

- It knows `initialize`, `ping`, `tools/list` and `tools/call`.
- Several calls may be open at once. They take turns, and one that waits lets the others go first, so answers can come in another order than the calls: go by the `id`. [More about it](behavior.md#several-calls-at-once). A cancelled one ends before its next step or its next piece of text, and gets no answer. When it could not bring back a text that it was replacing, the next answer has that text.
- It ends when its input ends.

The [cookbook](cookbook.md) has the calls.

## Answers

| The text begins with | `isError` | What it means |
|---|---|---|
| `Done:` | `false` | All steps were confirmed. `done_when` was there, if there was one |
| `STOPPED at step 2 of 3` | `true` | Step 1 is done. The rest was not, and the text says why |
| `NOTHING DONE:` | `true` | The call was not understood, and nothing began |
| Anything else | `false` | It was only a look |

With `--pictures`, a look at a game also has an image, as JPEG. These texts are written for a model, so do not build on their exact words.

## Good to know

- **The license.** Mitten is under the [AGPL-3.0](../LICENSE). If you ship it with your app, its license and its code have to come along. If you need other terms, open an issue.
- **Let the model write the calls.** The description of `act` is its manual. Pass it on as it is, because each hint in it is there for a reason.
- **Ask for one call.** In your own instructions, say that the whole job goes into one call with `done_when`. That is what makes it fast.
- **Give it time.** A job may take up to 10 minutes, when it waits for something. Your client should not give up earlier, and should be able to cancel.
- **One Mitten at a time.** Two would share one mouse and one keyboard.
