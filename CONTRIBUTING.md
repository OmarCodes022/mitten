# Working on Mitten

```bash
./build.sh   # makes build/mitten
./test.sh    # 1,694 checks with a pretended Mac
./release.sh # makes build/mitten.zip, for Apple chips and Intel
```

You need only Apple's command line tools (`xcode-select --install`). There is nothing to download, and the tests control no app and need no permission.

## Where things are

| Folder | What is in it |
|---|---|
| `core/` | The logic. It knows no Mac, only the three protocols in `Mac.swift` |
| `mac/` | The real Mac behind these protocols |
| `tests/` | A pretended Mac, and the checks |
| `brand/` | The logo in all versions, colors and words |

To find your way, read `core/Job.swift` (what a step may be), then `core/Act.swift` (what happens with it), then `core/Rules.swift` (what is locked).
What the model is told stands in `core/Server.swift`.

## The rules

1. **It works 20 times out of 20, in a real window.** If it does not get there, it stays out.
2. **Never slower.** What is not used costs nothing.
3. **One tool, and a manual of at most 500 words.** It is full. A new word needs an old one to go. A check counts them.
4. **It stops instead of guessing.**
5. **The effect is the proof.** That Mitten says "Done" proves nothing. Look at what the window has received.
6. **The locks stay in the program.** A sentence in the manual is no lock.

## A change, step by step

1. **A mistake first becomes a check.** `works(...)` is for what has to arrive, `stops(...)` for what has to stop with a certain reason. See it fail once before you repair it.
2. **Run `./test.sh`.** It takes seconds.
3. **Try it in a real window.** The real window decides, not the pretended one.
4. **If you touched the manual, ask the real model** in everyday words, several times. Changing the manual is changing the program.
5. **Bring [docs/behavior.md](docs/behavior.md) up to date.** If the program does something else than that page, one of them is wrong.

In your pull request, say what you tried, how often, on which macOS, and what you did not try.

What you contribute is under the [AGPL-3.0](LICENSE), like the rest.

## Reporting a mistake

Say which app, what you asked, and the answer of Mitten, which begins with `STOPPED` or `NOTHING DONE`. **Read that answer before you post it:** it tells what your window showed.
