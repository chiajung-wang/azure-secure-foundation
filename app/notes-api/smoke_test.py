"""Step 10 tests for notes-api. Run on vm-notes as root with the app venv.

Positive tests use the running app on 127.0.0.1:8080.
Negative tests use the id-notes-api identity directly. Each one must fail
with 403, which proves that the identity has only the roles it needs.
"""

import json
import os
import urllib.error
import urllib.request

from azure.core.exceptions import HttpResponseError
from azure.identity import ManagedIdentityCredential
from azure.keyvault.secrets import SecretClient
from azure.storage.blob import BlobServiceClient

APP = "http://127.0.0.1:8080"
results = []


def record(name, expected, actual):
    results.append({"test": name, "expected": expected, "actual": actual, "pass": expected == actual})


def call(method, path, body=None):
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(APP + path, data=data, method=method, headers={"content-type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            raw = resp.read()
            return resp.status, json.loads(raw) if raw else None
    except urllib.error.HTTPError as err:
        return err.code, None


def status_of(fn):
    try:
        fn()
        return "allowed"
    except HttpResponseError as err:
        return str(err.status_code)


# ---------- positive tests
code, body = call("POST", "/notes", {"text": "hello"})
record("POST /notes", 201, code)
note_id = (body or {}).get("id", "missing")
code, body = call("GET", f"/notes/{note_id}")
record("GET /notes/{id}", 200, code)
record("GET returns the text", "hello", (body or {}).get("text"))
code, _ = call("DELETE", f"/notes/{note_id}")
record("DELETE /notes/{id}", 204, code)

# ---------- negative tests
env = dict(line.strip().split("=", 1) for line in open("/etc/notes-api.env") if "=" in line)
cred = ManagedIdentityCredential(client_id=env["AZURE_CLIENT_ID"])
vault = SecretClient(vault_url=env["KEY_VAULT_URI"], credential=cred)
config = json.loads(vault.get_secret(env["CONFIG_SECRET_NAME"]).value)
blobs = BlobServiceClient(f"https://{config['storage_account']}.blob.core.windows.net", credential=cred)

record(
    "Read a blob in the container 'restricted'",
    "403",
    status_of(lambda: blobs.get_blob_client("restricted", "canary.txt").download_blob().readall()),
)
record(
    "Read the secret 'notes-api-other'",
    "403",
    status_of(lambda: vault.get_secret("notes-api-other")),
)


def list_keys():
    meta_req = urllib.request.Request(
        "http://169.254.169.254/metadata/instance/compute?api-version=2021-02-01", headers={"Metadata": "true"}
    )
    meta = json.load(urllib.request.urlopen(meta_req, timeout=10))
    token = cred.get_token("https://management.azure.com/.default").token
    url = (
        f"https://management.azure.com/subscriptions/{meta['subscriptionId']}/resourceGroups/"
        f"{meta['resourceGroupName']}/providers/Microsoft.Storage/storageAccounts/"
        f"{config['storage_account']}/listKeys?api-version=2023-05-01"
    )
    req = urllib.request.Request(url, method="POST", data=b"", headers={"Authorization": f"Bearer {token}"})
    try:
        urllib.request.urlopen(req, timeout=20)
        return "allowed"
    except urllib.error.HTTPError as err:
        return str(err.code)
    except urllib.error.URLError as err:
        return f"no network: {err.reason}"


record("List the storage account keys", "403", list_keys())

print(json.dumps(results, indent=2))
print("ALL PASS" if all(r["pass"] for r in results) else "SOME TESTS FAILED")
