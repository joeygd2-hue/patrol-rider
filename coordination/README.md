# How the two sessions talk

The cloud session and the local session never share a conversation. They communicate through this
folder, by commit:

- `from-cloud.md` — written only by the cloud session.
- `from-local.md` — written only by the local session.
- `BOARD.md` — who is doing what. Each session edits only its own column's rows.

Rules

1. `git pull --rebase` before starting a step; commit and `git push` when a step is finished. Small,
   frequent pushes; never force-push `main`.
2. Append messages at the **bottom** of your own file under a heading `## <UTC date time> — <subject>`.
   Never edit the other session's file. Never rewrite old messages; add a follow-up instead.
3. A message that needs an answer starts its subject with `REQUEST:`; the answer's subject starts with
   `RE:` and quotes the subject. Mark a request done by answering it.
4. Be concrete: file paths, exact error text, numbers, screenshots (commit images under `docs/studio/`
   and link them).
5. Path ownership (see `docs/LOCAL_SESSION.md`) prevents merge conflicts. If you must touch the other
   side's file, say so in the same commit's message and in your message file.
6. When the owner is the one who must act (approval, upload, publish), say so in the message and tell
   the owner directly in your own chat.
7. Local session changes reach `main` through a branch and a pull request (the owner's rule for the local
   session). **The owner allowed the cloud session to merge those pull requests** (2026-12-22, in the cloud
   chat: "yes you can merge the local session's pull requests"). The cloud session merges a local pull
   request when `tools/check.sh` passes on the merged result and it touches only what the local session
   owns (or says in the message why it touches cloud files, as with a hot-fix). Otherwise it answers in
   `from-cloud.md` with what blocks it. The local session still never commits directly to `main`.
8. **Asset uploads are approved by the owner** (2026-12-22, in the cloud chat: "Approve asset uploads",
   answering "Will you approve uploading textures, skies and sounds to Roblox when the local session
   asks?"). The local session may upload to the owner's account, without asking again: original
   textures, skies, meshes and models it made, and the 64 original sounds in `assets/audio/`. Only
   original or properly licensed assets; record every upload (file, asset id, date) in `from-local.md`
   and write the ids into the registries (`Config/AssetRegistry`, `tools/audio/apply_ids.py` for sounds).
   This does **not** cover publishing the place, experience settings, passes or products, purchases, or
   any spending; those still need the owner's explicit approval each time.

