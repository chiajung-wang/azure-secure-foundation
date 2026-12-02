# notes-api

A small FastAPI app for the project. It stores notes as blobs in the `notes` container.

The app has no keys or connection strings. It uses the managed identity `id-notes-api`:

- It reads the secret `notes-api-config` from Key Vault at start.
- It reads and writes blobs in the `notes` container only.

## Endpoints

| Method | Path | Result |
|---|---|---|
| `GET` | `/health` | `{"status": "ok"}` |
| `POST` | `/notes` | Makes a note from `{"text": "..."}` and returns its `id` |
| `GET` | `/notes/{id}` | Returns the note |
| `DELETE` | `/notes/{id}` | Deletes the note |

The app listens on `127.0.0.1:8080` on `vm-notes` only. Nothing outside the VM can reach it.

## Tests

`smoke_test.py` runs on the VM through Run Command. It runs three positive tests through the app and three negative tests with the app identity. Each negative test must return `403`.
