# Haven Key Bridge (Cloudflare Worker)

Temporary session bridge so the Haven desktop/mobile app can collect Wallhaven / Unsplash API keys via QR code instead of typing on the device.

## Flow

1. App calls `POST /session` → `{ sessionId, url, expiresAt }`.
2. App shows QR of `url` (`https://<worker>/k/<sessionId>`).
3. User scans on phone, fills key(s), submits.
4. App polls `GET /api/session/<sessionId>` until `status: "ready"`, then stores the key and closes the dialog.

Sessions expire after 15 minutes. Keys are single-read (deleted after first successful poll).

## Deploy

```bash
npm install
# Create KV namespace
npx wrangler kv namespace create SESSIONS
# Put the returned id into wrangler.toml (id + preview_id)
npx wrangler deploy
```

Copy the printed `*.workers.dev` URL into the Flutter app constant `kKeyBridgeBaseUrl`.

## Auth

No auth on the form by design — session IDs are 128-bit random and short-lived. Do not reuse sessions.
