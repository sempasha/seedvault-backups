# WebDAV backups

A small WebDAV server for phone backups (tested against
[Seedvault](https://github.com/seedvault-app/seedvault)), served over HTTPS with
a locally generated certificate.

The service is served at the machine hostname (`<hostname>.local`, e.g.
`webdav.local`). Certificates are stored in the `certs` Docker volume. The
certificate DNS name defaults to `${HOSTNAME}.local` and can be overridden with
`WEBDAV_DOMAIN`.

## Requirements

- Docker with the Compose plugin
- Access to `docker.x5food.tech` for the base images
- Internet access on the first build (the nginx DAV extension module is
  compiled from source)

## Setup

1. Copy the environment template and fill in the required values:

   ```bash
   cp .env.example .env
   $EDITOR .env
   ```

   Required variables:

   | Variable | Meaning |
   | --- | --- |
   | `WEBDAV_USER` | Basic-auth username |
   | `WEBDAV_PASSWORD` | Basic-auth password (prefer single quotes) |
   | `WEBDAV_DATA_DIR` | Host directory for backups, e.g. `./data` |

   Relative paths are resolved from this directory; `~` is not expanded.
   Optional variables are documented in `.env.example`.

   Compose uses required-variable expressions, so any command (`up`, `down`,
   `logs`, ...) fails with a clear message while a required value is empty.

2. Start the stack:

   ```bash
   docker compose up -d --build
   ```

   The first run builds `local/backups-webdav:1.26.0` from the internal nginx
   image and starts three services:

   - `certificates` — one-shot certificate generation
   - `prepare` — creates the data directory and htpasswd file
   - `webdav` — nginx with WebDAV over TLS

3. Check the status:

   ```bash
   docker compose ps
   docker compose logs -f webdav
   ```

The examples below use `webdav.local`; replace it with your actual hostname.

## Connecting

- WebDAV URL: `https://webdav.local/webdav`
- Credentials: `WEBDAV_USER` / `WEBDAV_PASSWORD` from `.env`
- CA certificate: `http://webdav.local/cert` or
  `https://webdav.local/cert` (no authentication required)

For Seedvault: choose WebDAV as storage and enter
`https://webdav.local/webdav` as the URL together with the credentials.
Seedvault requires `PROPFIND`/`OPTIONS`, which this nginx build supports.

The plain HTTP listener only serves `/cert`; every other HTTP request is
redirected to HTTPS, so credentials are never sent unencrypted. The redirect
uses the published `WEBDAV_HTTPS_PORT` from `.env`, including an explicit port
when it is not `443`.

If `WEBDAV_HTTP_PORT` / `WEBDAV_HTTPS_PORT` are not `80` / `443`, include them
in the URLs, for example:

```text
http://webdav.local:8080/cert
https://webdav.local:8443/webdav
```

### Trusting the certificate on Android

The server uses a private CA, so the CA certificate must be installed on the
phone:

1. Download the CA certificate from `http://webdav.local/cert`.
2. Open Android Settings → Security → Encryption & credentials →
   Install a certificate → CA certificate.
3. Select the downloaded `ca.cert`.

Seedvault explicitly trusts user-installed CAs, so the WebDAV connection will
validate after this step.

## Data and permissions

Backups are stored in the directory set by `WEBDAV_DATA_DIR`. Nginx runs as
`WEBDAV_UID:WEBDAV_GID` (default `1000:1000`), and the `prepare` service sets the
top-level directory ownership to match. This keeps backup files owned by your
host user.

The directory is created automatically if it does not exist. If you point it at
an existing directory with data owned by a different user, adjust
`WEBDAV_UID`/`WEBDAV_GID` or fix ownership yourself.

## Certificates

Certificates are stored in the `certs` Docker volume. With the fixed Compose
project name in this repository, the Docker volume is `backups-webdav_certs`.

The certificates image generates:

- `ca.cert` / `ca.key` — private CA
- `server.cert` / `server.key` — WebDAV server certificate and key

The certificate DNS name is `WEBDAV_DOMAIN`, which defaults to
`${HOSTNAME}.local`. Set `WEBDAV_DOMAIN` in `.env` to override it. The
certificate contains only that DNS name; no IP SANs are added.

The service runs `/bin/generate --keep-files`, so existing certificates are kept
on later starts. The CA certificate is served at `/cert`; the filename/path is
controlled by `CA_CERT_FILE`.

### Using your own CA

You can put an existing CA certificate and key into the volume before starting
the stack. The generator will keep the CA and sign the WebDAV server certificate
with it.

Prepare the files on the host, for example:

```bash
mkdir -p my-ca
cp /path/to/ca.crt my-ca/ca.crt
cp /path/to/ca.key my-ca/ca.key
chmod 0644 my-ca/ca.crt
chmod 0600 my-ca/ca.key
```

Copy them into the `certs` volume using the certificates service:

```bash
docker compose run --rm --no-deps \
  -v "$PWD/my-ca:/source:ro" \
  --entrypoint sh certificates \
  -c 'mkdir -p /certs/my-ca &&
      cp /source/ca.crt /source/ca.key /certs/my-ca/ &&
      chmod 0644 /certs/my-ca/ca.crt &&
      chmod 0600 /certs/my-ca/ca.key'
```

Then point the generator at them in `.env`:

```dotenv
CA_CERT_FILE=my-ca/ca.crt
CA_KEY_FILE=my-ca/ca.key
```

Relative paths are resolved from the volume root (`/certs`). Absolute paths must
also be inside `/certs`.

The CA certificate must be readable by nginx (`0644` is fine). The CA key can
remain `0600`; only the generator needs it.

If the CA files are absent, the image generates a new CA using the configured CA
subject defaults.

### Server subject

Default server certificate subject:

```text
CN = WebDav Server
C  = XX
ST = State
L  = Locality
O  = Organization
OU = Unit
```

The CN is a display name. TLS hostname validation uses the SAN, which remains
`WEBDAV_DOMAIN` (for example `DNS:webdav.local`).

Override the server subject in `.env`:

```dotenv
SERVER_CERT_SUBJECT_COMMON_NAME=WebDav Server
SERVER_CERT_SUBJECT_COUNTRY_NAME=XX
SERVER_CERT_SUBJECT_STATE_OR_PROVINCE_NAME=State
SERVER_CERT_SUBJECT_LOCALITY=Locality
SERVER_CERT_SUBJECT_ORGANIZATION=Organization
SERVER_CERT_SUBJECT_ORGANIZATIONAL_UNIT=Unit
```

### CA subject

Default CA subject:

```text
CN = Private WebDav CA
C  = XX
ST = State
L  = Locality
O  = Organization
OU = Unit
```

Override any of these in `.env`:

```dotenv
CA_CERT_SUBJECT_COMMON_NAME=Private WebDav CA
CA_CERT_SUBJECT_COUNTRY_NAME=XX
CA_CERT_SUBJECT_STATE_OR_PROVINCE_NAME=State
CA_CERT_SUBJECT_LOCALITY=Locality
CA_CERT_SUBJECT_ORGANIZATION=Organization
CA_CERT_SUBJECT_ORGANIZATIONAL_UNIT=Unit
```

`XX` is a two-letter placeholder because X.509 country names are limited to two
characters. Use a real ISO 3166-1 alpha-2 code if you prefer.

### Regenerating certificates

Because `--keep-files` is used, changing `WEBDAV_DOMAIN`, the CA subject, or the
server subject does not overwrite existing certificates.

To regenerate the server certificate while keeping the CA:

```bash
docker compose run --rm --no-deps --entrypoint sh certificates \
  -c 'rm -f /certs/server.cert /certs/server.key /certs/server.certAndKey'
docker compose up -d
docker compose restart webdav
```

No CA reinstall is needed in that case.

To generate a completely new CA, clear the certificate volume:

```bash
docker compose run --rm --no-deps --entrypoint sh certificates \
  -c 'rm -rf /certs/*'
docker compose up -d
docker compose restart webdav
```

Then install the new CA from `/cert` on the phone.

If you preloaded a custom CA with custom filenames, keep `CA_CERT_FILE` and
`CA_KEY_FILE` set in `.env` so the generator finds it.

## Troubleshooting

- **`required variable ... is missing a value`** — fill in `.env` (see above).
- **`<hostname>.local` resolves to the wrong address** — Avahi may advertise
  Docker bridge addresses such as `169.254.0.1`. The certificate only covers the
  hostname, so fix mDNS/DNS resolution; using an IP address will cause a
  certificate name mismatch. Alternatively, restrict Avahi to the Wi-Fi
  interface (`allow-interfaces=wlo1` in `/etc/avahi/avahi-daemon.conf`).
- **Certificate warning** — install the CA from `/cert` as a user CA on the
  client.
- **Permission denied when uploading** — check that `WEBDAV_UID`/`WEBDAV_GID`
  match the owner of `WEBDAV_DATA_DIR`.

## Stopping

```bash
docker compose down
```

The generated certificates remain in the `certs` Docker volume; backups remain
in the configured data directory.
