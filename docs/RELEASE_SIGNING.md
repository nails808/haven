# Production APK signing & GitHub Release

## Secrets (repo Settings → Secrets and variables → Actions)

| Secret | Description |
|--------|-------------|
| `KEYSTORE_BASE64` | Base64 of the upload keystore (`.jks` / `.keystore`) |
| `KEYSTORE_PASSWORD` | Keystore store password |
| `KEY_PASSWORD` | Key password |
| `KEY_ALIAS` | Key alias inside the keystore |

Generate encoding locally:

```bash
base64 -w0 upload-keystore.jks > keystore.b64
# paste contents of keystore.b64 into KEYSTORE_BASE64
```

Create a keystore if you do not have one:

```bash
keytool -genkey -v -keystore upload-keystore.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

## Trigger a release

1. **Tag push (preferred)**  
   ```bash
   git tag v1.0.1
   git push origin v1.0.1
   ```

2. **Manual** — Actions → **Release Build** → Run workflow  
   Optional version input (defaults to `pubspec.yaml` version).

The workflow:

1. Runs CI (analyze + tests)
2. Builds **signed** universal + per-ABI release APKs
3. Builds Windows MSIX (best-effort)
4. Publishes a GitHub Release with `make_latest: true` and attaches the APKs

## Local signed build

```bash
# android/key.properties
storePassword=...
keyPassword=...
keyAlias=upload
storeFile=app/upload-keystore.jks

flutter build apk --release
```
