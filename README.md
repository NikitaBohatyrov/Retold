# Retold

Tell the stories of your life out loud, and Retold turns them into a book.

Record whenever a story comes to you. Retold writes down what you said, tells you later what each recording is about,
and works the recordings you pick into the chapters of a book, in the tone you choose.

> A first version. It is tested in the simulator, and not yet on a real iPhone with a real AI account.

## How it works

1. **Record.** The sound stays on the iPhone.
2. **Transcribe and summarise.** [Whisper](https://github.com/argmaxinc/argmax-oss-swift) writes the story down on the
   iPhone, in about a hundred languages, and Apple's on-device model says what it is about.
3. **Write.** Text only goes to the reader's own AI account through
   [AI Connect](https://github.com/tensorpass/aiconnect). The AI edits the book with a few tools, on a draft the reader
   keeps or discards.
4. **Read.** The pages turn like a book's, two at a time where there is room, and can be printed. A book can be drawn
   from many recordings, and a recording can appear in many books.
5. **Talk to your book.** In a chat from the reader's menu you can change the style of the whole story, add or remove
   parts, and leave rules such as "never use my brother's real name" that every later writing follows.

**A sample book.** An empty shelf offers "The Harbour Years": two finished chapters with the recordings they came from,
and a third recording to work in yourself. The teller, Marta Vale, is invented, and her voice was made with
[ElevenLabs](https://elevenlabs.io).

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

## AI Connect inside an iPhone app

AI Connect is a JavaScript SDK for websites. Retold runs it in one web view, served from the app itself on `localhost`,
which gives the SDK the web origin it needs. Swift sends in a task, and each tool call comes back to Swift. The sign-in
window opens in a second web view, because the first one waits for its answer.

"Talk to your book" is AI Connect's own React chat in Retold's colours. It shares the sign-in with the writing, and its
tools are the Swift ones that edit the draft. It loads only when the chat is opened.

## Run it

Xcode 27 or later, iOS 26.1 or later.

```bash
open Retold.xcodeproj
scripts/test.sh <simulator id>
scripts/run.sh <simulator id> -mock   # sample stories, and an AI that is only played
```

The AI page is already built into the app. To change it, edit `AIPage/src` and run `npm ci && npm run build` in `AIPage`.
