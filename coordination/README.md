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
