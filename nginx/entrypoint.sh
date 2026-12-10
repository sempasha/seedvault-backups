#!/bin/sh
set -eu

: "${WEBDAV_HTTPS_PORT:?WEBDAV_HTTPS_PORT must be set by Docker Compose}"
: "${CA_CERT_FILE:?CA_CERT_FILE must be set by Docker Compose}"

port="$WEBDAV_HTTPS_PORT"

case "$port" in
    ''|*[!0-9]*)
        echo "Invalid WEBDAV_HTTPS_PORT: '$port' (expected a number)" >&2
        exit 1
        ;;
esac

if [ "$port" -lt 1 ] || [ "$port" -gt 65535 ]; then
    echo "WEBDAV_HTTPS_PORT out of range: $port" >&2
    exit 1
fi

if [ "$port" = "443" ]; then
    suffix=""
else
    suffix=":$port"
fi

ca_cert_file="$CA_CERT_FILE"

case "$ca_cert_file" in
    *..*|*[!A-Za-z0-9._/-]*)
        echo "Invalid CA_CERT_FILE: '$ca_cert_file'" >&2
        exit 1
        ;;
esac

case "$ca_cert_file" in
    /*) ca_cert_path="$ca_cert_file" ;;
    *) ca_cert_path="/certs/$ca_cert_file" ;;
esac

case "$ca_cert_path" in
    /certs/?*) ;;
    *)
        echo "CA_CERT_FILE must resolve inside /certs" >&2
        exit 1
        ;;
esac

sed \
    -e "s|@@HTTPS_PORT_SUFFIX@@|$suffix|g" \
    -e "s|@@CA_CERT_PATH@@|$ca_cert_path|g" \
    /etc/nginx/nginx.conf.template > /tmp/nginx.conf

exec /usr/sbin/nginx -c /tmp/nginx.conf -g 'daemon off;'
