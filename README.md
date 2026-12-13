# 📝 Community Notes for Telegram iOS

**Channel posts, fact-checked by the people who read them.** Readers add context with a source, and it shows up under the post once people who usually disagree rate it helpful. Writers stay anonymous behind an alias with a public track record.

<img src="Media/preview.jpg" width="480" alt="Community Notes demo: the writer's profile on the rating sheet">

▶︎ [Media/demo.mp4](Media/demo.mp4): 1920×1920, 60 fps, about 16 s. Built from simulator recordings of this patch in demo mode, with a made-up channel ("Pigeon Post") and made-up avatars only. The film adds the zoom-ins, the note lifting out of the post at the start and the tap rings, drawn in [demo-video/](demo-video/). Everything else on the phone's screen is the app.

## Why

Channels are where much of Telegram's news gets read, and a viral post can reach millions before anyone corrects it. Telegram already shows fact checks under posts, but only from organisations it works with, in some countries. Community Notes on X showed that readers can do this at scale: a note is shown only once people who usually disagree both rate it helpful, so it can't be voted in by one side. This patch brings that model to channels, in Telegram's own design, under the block fact checks already use.

## What it does

1. **A note under the post.** A post with a note shows a **Readers added context** block under its text: the note, its source link and a line saying readers wrote it and Telegram doesn't write or approve notes. A badge, **Rate it**, sits beside the title.
2. **Rate it.** Tapping the badge (or **Rate Context** in the post's menu) opens the sheet **Is this note helpful?**. The note flies up from the post into the sheet, and the sheet's mark (a speech bubble with a pencil) draws itself in. Three answers: **Helpful**, **Somewhat** and **Not helpful**.
3. **Who wrote it.** The sheet's first row reads **Written by Calm Otter**, with "Top writer: 212 notes, 78% rated helpful." Tapping it opens the writer's profile card:
   - the alias and its picture, an emoji on one of Telegram's peer colours;
   - a **Top writer** tag;
   - the record: notes written, the share rated helpful and the month they started;
   - and why it's anonymous: "Writers use an alias. Telegram never shows who is behind it, not even to the channel."
4. **After rating,** the note flies back into the post, and the badge's words roll to **Rated helpful** (or **Rated somewhat helpful**, **Rated not helpful**) with a glint.
5. **Add Context.** Long-press any channel post, tap **Add Context**, write the note and a source, then **Submit**. Until enough readers rate it helpful, only you see it, as **Your note** with a count ("5 of 20 ratings"). It goes live for everyone once it reaches the threshold. **Edit Your Note** changes it, and an empty edit withdraws it.

A note never replaces a real fact check: when a post has one, the fact check is shown.

### Why an alias

On X, note writers are anonymous, so they can write about the powerful without being targeted for it. On Telegram the same risk is sharper: channel owners can see who reacts and who comments, and many readers live where writing the wrong thing is dangerous. A real name would keep people from writing. Pure anonymity would make every note look the same, which doesn't help readers either. An alias is the middle: each writer gets a fixed made-up name ("Calm Otter"), it builds a record readers can weigh, and nobody (the channel included) learns who is behind it.

## How it works

| Piece | Where |
|---|---|
| `CommunityNoteMessageAttribute`, a message attribute that stores the note: text and entities, its status (needs ratings / shown), whether it's yours, your rating, the helpful count and threshold, and the writer's alias and record (`Author`). It is stored like `FactCheckMessageAttribute` | `TelegramCore/Sources/SyncCore/SyncCore_CommunityNoteMessageAttribute.swift`, registered in `AccountManager.swift`, read through `Message.communityNoteAttribute` (`MessageUtils.swift`) |
| `TelegramEngine.Messages.addCommunityNote`, `rateCommunityNote` and `updateCommunityNote`. Today they update the local message (see Limitations) | `TelegramCore/Sources/TelegramEngine/Messages/CommunityNotes.swift` |
| The note block in the post. It reuses the fact check's bubble content node: a note takes the fact check's place when the post has none. Its badge's text rolls letter by letter on a pill that springs to the new width. It also provides the picture the rating sheet flies in and out | `ChatMessageFactCheckBubbleContentNode.swift`, `ChatMessageBubbleItemNode.swift` |
| `CommunityNoteRatingScreen`, the sheet: header mark, the note, the writer's row and three explainer rows, and the three answers. The flight from and back into the post | `submodules/TelegramUI/Components/CommunityNotes/Sources/CommunityNoteRatingScreen.swift` |
| `CommunityNoteAuthorCardView`, the writer's profile card, and the alias's avatar | `…/CommunityNotes/Sources/CommunityNoteAuthor.swift` |
| `CommunityNotesIcon`, the mark: a speech bubble with a pencil writing its second line, drawn in code on Telegram's Message and Edit icon geometry. `CommunityNotesIconView` plays its arrival (the bubble springs in, the pencil lands and writes) | `…/CommunityNotes/Sources/CommunityNotesIcon.swift` |
| The composer (Add Context / Edit Your Note) on the app's alert, and every string (`CommunityNotesStrings`) | `…/CommunityNotes/Sources/CommunityNotes.swift` |
| **Add Context**, **Edit Your Note** or **Rate Context** in a channel post's context menu | `ChatInterfaceStateContextMenus.swift` |
| The alert's text is drawn with the alert, not in the background. Drawn in the background, the composer's explanation showed up late when it opened beside the keyboard | `AlertComponent/Sources/AlertContent.swift` (one line, also helps Add Fact Check) |

## Repository

```
patches/0001-community-notes.patch            the feature, as git format-patch against upstream (see "Apply")
patches/0002-demo-mode-recording-aid.patch    optional: the demo mode the film was recorded in (see below)
submodules/…                                  the feature's new files, at their upstream paths, for reading
Media/demo.mp4                                the product film (square, 60 fps)
Media/preview.jpg                             a still for this README
demo-video/                                   the Remotion project that composites the film (code only; its recordings and device frame are not included)
LICENSE
```

**Demo mode (0002)** exists so that a recording never shows a real account. It builds on the demo mode of [Hidden Messages](https://github.com/skiezest/telegram-hidden-messages), which seeds fictional chats and a theme and keeps the real account's chats, folders and stories off screen. Launched with `TG_DEMO=1 TG_DEMO_NOTES=1`, the app adds the made-up channel "Pigeon Post" with a noted post, and an official-looking **Community Notes** bot whose message says "A post you reacted to got a Community Note", quotes the note and links to the post. The bot is a way to start the film, not part of this proposal (though a notice like it is how readers of a post would learn of a new note). `TG_DEMO_THEME=skyblue` is the light blue theme the film uses. It is a recording aid and isn't meant for upstream.

## Apply

Pinned to upstream `TelegramMessenger/Telegram-iOS` at **`4334a025cfdfcbf10ed5d98d5f07914797e7c19f`** (30 Nov 2026).

```sh
git clone --recursive -j8 https://github.com/TelegramMessenger/Telegram-iOS.git
cd Telegram-iOS
git checkout 4334a025cfdfcbf10ed5d98d5f07914797e7c19f
git submodule update --init --recursive
git apply --check ../telegram-community-notes/patches/0001-community-notes.patch
git am ../telegram-community-notes/patches/0001-community-notes.patch   # or: git apply …
```

Then build for the simulator as the upstream README describes (`Make.py build … --configuration=debug_sim_arm64`).

For the demo mode, apply Hidden Messages' two patches first, then this repo's two, in this order:

```sh
git am ../telegram-hidden-messages/patches/0001-hidden-messages-and-hidden-chats.patch \
       ../telegram-hidden-messages/patches/0002-demo-mode-recording-aid.patch \
       ../telegram-community-notes/patches/0001-community-notes.patch \
       ../telegram-community-notes/patches/0002-demo-mode-recording-aid.patch
```

**Note:** the bundled `build-system/fake-codesigning` profiles expired on 2026-10-30. Simulator builds then need `--//Telegram:disableProvisioningProfiles` passed to Bazel (see "Verified").

## Verified

On 13 Dec 2026, against `4334a025`:
- `0001` applies cleanly to upstream on its own, without Hidden Messages.
- With `0001` alone (no demo mode, no Hidden Messages), `Telegram/Telegram` builds for the simulator with Bazel 9.2.0, Xcode's toolchain, `-c dbg --ios_multi_cpus=sim_arm64 --//Telegram:disableProvisioningProfiles`.
- Hidden Messages' `0001` and `0002`, then this repo's `0001` and `0002`, apply in that order and give exactly the tree the film was recorded from. The app runs on an iPhone 18 Pro simulator (iOS 27), and every step in the film was recorded from it.

## Limitations and what it needs from the server

- **The client half only.** Notes, ratings and writers' records live in the local message here. A shipped version needs the server to do the part that makes Community Notes work:
  - `messages.addNote(peer, msg_id, text, entities)` and `messages.rateNote(peer, msg_id, rating)`;
  - the note pushed with the post, its status and counts included, as fact checks already are (`factCheck` on `message`);
  - the bridging algorithm that decides when a note is shown (helpful to raters who usually disagree), computed over rating history, as X's open-source scorer does;
  - aliases issued per writer and kept apart from accounts, with their records.
- A notice to readers who reacted to a post when it gets a note, as the demo's bot shows, would also come from the server.
- Channels only. Groups, comments and stories are not covered.
- English strings only (`CommunityNotesStrings`). A shipped version moves them to `Localizable.strings`.

## Credits

Concept, code and demo were made with AI assistance (Claude), following @designers' *Designers × AI* call.
