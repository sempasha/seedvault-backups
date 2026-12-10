ARG BASE_IMAGE=docker.x5food.tech/arch-platform/images/nginx-1.26:1.0.0

FROM ${BASE_IMAGE} AS build

ARG DAV_EXT_VERSION=3.0.0

# Build nginx-dav-ext-module against the exact nginx version shipped in the
# base image. Dynamic modules built with --with-compat can be loaded by it.
RUN apk add --no-cache --virtual .build-deps \
        gcc \
        libc-dev \
        make \
        libxml2-dev \
        libxslt-dev \
        pcre2-dev \
        zlib-dev \
        openssl-dev \
        linux-headers \
        curl \
        tar \
    && mkdir -p /src \
    && cd /src \
    && curl -fsSL -o nginx.tar.gz "https://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz" \
    && curl -fsSL -o dav-ext.tar.gz "https://github.com/arut/nginx-dav-ext-module/archive/refs/tags/v${DAV_EXT_VERSION}.tar.gz" \
    && tar -xzf nginx.tar.gz \
    && tar -xzf dav-ext.tar.gz \
    && cd "nginx-${NGINX_VERSION}" \
    && ./configure \
        --with-compat \
        --with-http_dav_module \
        --add-dynamic-module="../nginx-dav-ext-module-${DAV_EXT_VERSION}" \
    && make modules \
    && cp objs/ngx_http_dav_ext_module.so /tmp/

FROM ${BASE_IMAGE}

COPY --from=build /tmp/ngx_http_dav_ext_module.so /usr/lib/nginx/modules/
