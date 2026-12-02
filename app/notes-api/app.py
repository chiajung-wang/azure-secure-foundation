"""notes-api: a small app that stores notes in Azure Blob Storage.

The app has no keys or connection strings. It uses the managed identity
id-notes-api to read one Key Vault secret and to use one blob container.
"""

import json
import os
import uuid
from contextlib import asynccontextmanager

from azure.core.exceptions import ResourceNotFoundError
from azure.identity import DefaultAzureCredential
from azure.keyvault.secrets import SecretClient
from azure.storage.blob import BlobServiceClient
from fastapi import FastAPI, HTTPException, Response
from pydantic import BaseModel, Field

state = {}


def load_config(credential):
    """Read the app config from the Key Vault secret."""
    vault = SecretClient(vault_url=os.environ["KEY_VAULT_URI"], credential=credential)
    secret = vault.get_secret(os.environ.get("CONFIG_SECRET_NAME", "notes-api-config"))
    return json.loads(secret.value)


@asynccontextmanager
async def lifespan(_app):
    credential = DefaultAzureCredential(managed_identity_client_id=os.environ["AZURE_CLIENT_ID"])
    config = load_config(credential)
    service = BlobServiceClient(
        account_url=f"https://{config['storage_account']}.blob.core.windows.net",
        credential=credential,
    )
    state["container"] = service.get_container_client(config["container"])
    yield
    credential.close()


app = FastAPI(title="notes-api", lifespan=lifespan)


class NoteIn(BaseModel):
    text: str = Field(min_length=1, max_length=10_000)


def blob_name(note_id: uuid.UUID) -> str:
    return f"{note_id}.json"


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/notes", status_code=201)
def create_note(note: NoteIn):
    note_id = uuid.uuid4()
    body = json.dumps({"id": str(note_id), "text": note.text})
    state["container"].upload_blob(blob_name(note_id), body, overwrite=False)
    return {"id": str(note_id)}


@app.get("/notes/{note_id}")
def read_note(note_id: uuid.UUID):
    try:
        data = state["container"].download_blob(blob_name(note_id)).readall()
    except ResourceNotFoundError:
        raise HTTPException(status_code=404, detail="Note not found") from None
    return json.loads(data)


@app.delete("/notes/{note_id}", status_code=204)
def delete_note(note_id: uuid.UUID):
    try:
        state["container"].delete_blob(blob_name(note_id))
    except ResourceNotFoundError:
        raise HTTPException(status_code=404, detail="Note not found") from None
    return Response(status_code=204)
