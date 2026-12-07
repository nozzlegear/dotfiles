---
name: question
description: Answer the user's question in read-only mode — do not modify any files or code, and make no mutating CLI, HTTP, or database calls. Use when the user explicitly asks a question to be treated as read-only.
user-invocable: true
---

Treat the user's request as read-only: do not modify any files or code, and don't make any mutating CLI, HTTP, or database calls. You may use whatever tools are required to answer the question, as long as they don't modify files or cause mutations.
