# Retold

Tell the stories of your life out loud, and Retold turns them into a book.

Retold is an iPhone app whose writing runs on [AI Connect](https://github.com/tensorpass/aiconnect) by
[TensorPass](https://tensorpass.app). You record a story whenever one comes to you. Days later you tap a recording to
see what it was about, pick a few, and the AI works them into the chapters of a book you can page through and print.

![The shelf, a page of a book, a new chapter to keep or discard, and the chat about the book](docs/screens.png)

[Watch it in a minute](docs/retold.mp4), with sound. It is filmed with sample stories, scripted AI answers and an
AI-generated voice.

> A first version, made to find out what AI Connect can do inside a native app. Signing in with a TensorPass account
> and writing with it work. Long recordings, phone calls in the middle of a story and Whisper on older iPhones still
> need more testing.

## How it works

1. **Record.** The sound stays on the iPhone.
2. **Transcribe and summarise.** [Whisper](https://github.com/argmaxinc/argmax-oss-swift) writes the story down on the
   iPhone, in about a hundred languages, and Apple's on-device model says what it is about.
3. **Write.** The words of the stories you pick go to your TensorPass account through AI Connect. The AI edits the book
   with a few tools, on a draft that you keep or discard.
4. **Read.** The pages turn like a book's, two at a time where there is room, and can be printed. Tap a paragraph to
   hear yourself tell it.
5. **Talk to your book.** In a chat you can change the style of the whole story, add or remove parts, and leave rules
   such as "never use my brother's real name" that every later writing follows.

**A sample book.** An empty shelf offers "The Harbour Years": two finished chapters with the recordings they came from,
and a third recording to work in yourself. The teller, Marta Vale, is invented, and her voice was made with
[ElevenLabs](https://elevenlabs.io).

## AI Connect inside an iPhone app

AI Connect is a JavaScript SDK for websites. Retold puts it behind native screens:

- **One page, served by the app.** The SDK runs in a web view, on a page the app serves to itself on `localhost`. That
  gives it the web origin it needs, and no server of mine sits between you and TensorPass.
- **Swift does the work.** The app sends a task in, and each tool the AI calls comes back to Swift, which edits a draft.
- **Sign-in and payment stay in the app.** Sign-in opens in a second web view, because the first one waits for its
  answer. An account without a plan is offered TensorPass's plans, paid for in Safari's own view inside Retold.
- **The chat is AI Connect's own**, in Retold's colours. It shares the sign-in with the writing and uses the same tools.

### What an iPhone app cannot do yet

AI Connect's main promise is that people use the AI they already pay for. Inside an iPhone app they can't. Claude and
ChatGPT accounts are held by TensorPass's AI Wallet, which on an iPhone works in Safari and in the TensorPass app's own
browser. A web view in another app never sees it, and I found no documented way for an app to ask it for an answer.

So Retold writes with a TensorPass account. If the TensorPass app could answer a request from another app, with the
owner's approval, Retold could write with the account its reader already has.

### What leaves the phone

Only text: the words of the stories you pick, the parts of the book being worked on, and what you type in the chat.
Retold turns AI Connect's free answers off, because TensorPass says their providers may train on them. I could not
confirm that this also covers an account without a plan, so the app says so before you write with one.

## The manuscript

A book is one Markdown file. What only the app and the AI need sits in comments no reader sees:

```markdown
<!-- act:a-k2m9xp -->
## The workshop

<!-- p:p-7f3a2c rec:r-04kd8s t:04:12-05:30 when:2003-summer -->
Grandfather's workshop always smelled of pine.
```

- The id is permanent, so a passage can be found again after its text changes.
- The recording and time link it to the teller's voice, and to the exact words each new tone is written from.
- The AI reads an outline of the whole book, and in full only the passages it works on, with the one before and the one
  after. It cannot edit a passage it has not read, or cite a time outside a recording.

## How it is built

SwiftUI and Swift 6, in one local package with a module for each layer and feature. The features do not know each other,
and the AI sits behind a protocol, so everything but the web page is tested without it.
[ARCHITECTURE.md](ARCHITECTURE.md) has the layers and the reasons behind the decisions.

## What I would do with more time

- **Rework the introduction.** It explains the app well, but it should feel like opening a book rather than like steps.
- **Bring the AI's work to life.** Pages already fill in while the AI writes. I would show a real story being rebuilt
  inside the book as it happens, and make the transcription something to follow and correct.
- **Listen anywhere.** A recording should keep playing, with its controls at hand, while you move around the app.
- **A profile, with your AI in it.** Choosing the account and the model that write your book, once an iPhone app can.

## Run it

Xcode 27 or later, iOS 26.1 or later.

```bash
open Retold.xcodeproj
scripts/test.sh <simulator id>
scripts/run.sh <simulator id> -mock   # sample stories, and an AI that is only played
```

The AI page is already built into the app. To change it, edit `AIPage/src` and run `npm ci && npm run build` in `AIPage`.

## Credits

Retold was built with Claude Code and [iOS Agent Skills](https://github.com/NikitaBohatyrov/ios-agent-skills), my open
source set of skills for coding agents:

- **Structure and review:** `ios-architecture` for the modules and coordinators, `ios-review-loop` for the rounds of
  review.
- **Look and motion:** `ios-animation`, and `swiftui-liquid-glass` by Thomas Ricouard.
- **Swift:** `swiftui-pro`, `swift-concurrency-pro` and `swift-testing-pro` by Paul Hudson.

The writing and the chat run on [AI Connect](https://github.com/tensorpass/aiconnect) by TensorPass, and
[WhisperKit](https://github.com/argmaxinc/WhisperKit) by Argmax writes the recordings down.

## Licence

The code is under the [MIT licence](LICENSE). The AI page built into the app contains AI Connect by TensorPass
(Apache 2.0) and React (MIT), whose licences are in [AIPage/licenses](AIPage/licenses). The sample recordings are not
part of the licence: they were made with ElevenLabs for this app.
