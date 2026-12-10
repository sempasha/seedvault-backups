#!/bin/sh
set -eu

: "${WEBDAV_USER:?WEBDAV_USER is required}"
: "${WEBDAV_PASSWORD:?WEBDAV_PASSWORD is required}"

: "${WEBDAV_UID:?WEBDAV_UID must be set by Docker Compose}"
: "${WEBDAV_GID:?WEBDAV_GID must be set by Docker Compose}"

UID_="$WEBDAV_UID"
GID_="$WEBDAV_GID"

mkdir -p /data /auth
chown "$UID_:$GID_" /data
chmod 0750 /data

# Write atomically so nginx never reads a partially written file.
tmp="$(mktemp /auth/.htpasswd.XXXXXX)"
trap 'rm -f "$tmp"' EXIT
htpasswd -nbB "$WEBDAV_USER" "$WEBDAV_PASSWORD" > "$tmp"
chown "$UID_:$GID_" "$tmp"
chmod 0400 "$tmp"
mv "$tmp" /auth/htpasswd
trap - EXIT

echo "Prepared /data and basic-auth credentials for user '$WEBDAV_USER'."
