FROM golang:1.25 AS sablier-proxywasm-builder

ARG SABLIER_PROXYWASM_VERSION=1.0.2

ADD https://github.com/sablierapp/sablier-proxywasm-plugin/archive/refs/tags/v${SABLIER_PROXYWASM_VERSION}.tar.gz /tmp/sablier-proxywasm-plugin-${SABLIER_PROXYWASM_VERSION}.tar.gz
WORKDIR /tmp
RUN set -x \
    && tar -xf sablier-proxywasm-plugin-${SABLIER_PROXYWASM_VERSION}.tar.gz \
    && mkdir -p /go/src/sablier/plugins \
    && cp -r sablier-proxywasm-plugin-${SABLIER_PROXYWASM_VERSION} /go/src/sablier/plugins/proxyasm \
    && cd /go/src/sablier/plugins/proxyasm \
    && go mod download \
    && make build


FROM debian:trixie-slim

ARG NGINX_VERSION=1.29.3
ARG WASMTIME_VERSION=26.0.1
ARG WASMX_VERSION=prerelease-0.6.0

WORKDIR /tmp

ADD https://nginx.org/download/nginx-1.29.3.tar.gz \
    https://github.com/bytecodealliance/wasmtime/releases/download/v${WASMTIME_VERSION}/wasmtime-v${WASMTIME_VERSION}-x86_64-linux-c-api.tar.xz \
    https://github.com/Kong/ngx_wasm_module/releases/download/${WASMX_VERSION}/ngx_wasmx_module-${WASMX_VERSION}.tar.gz \
    .

RUN set -x \
    && groupadd --system --gid 101 nginx \
    && useradd --system --gid nginx --no-create-home --home /nonexistent --comment "nginx user" --shell /bin/false --uid 101 nginx \
    && apt-get update \
    && apt-get install --no-install-recommends --no-install-suggests -y gnupg1 ca-certificates build-essential libpcre2-dev libssl-dev zlib1g-dev \
    && tar -xf "nginx-${NGINX_VERSION}.tar.gz" \
    && tar -xf "wasmtime-v${WASMTIME_VERSION}-x86_64-linux-c-api.tar.xz" -C /opt \
    && tar -xf "ngx_wasmx_module-${WASMX_VERSION}.tar.gz" \
    && cd "nginx-${NGINX_VERSION}" \
    && ./configure \
         --user=nginx \
         --group=nginx \
         --prefix=/usr/share/nginx \
         --sbin-path=/usr/sbin/nginx \
         --conf-path=/etc/nginx/nginx.conf \
         --pid-path=/run/nginx.pid \
         --lock-path=/run/lock/subsys/nginx \
         --error-log-path=/var/log/nginx/error.log \
         --http-log-path=/var/log/nginx/access.log \
         --with-http_gzip_static_module \
         --with-http_stub_status_module \
         --with-http_ssl_module \
         --with-http_v2_module \
         --with-pcre \
         --with-file-aio \
         --add-module="/tmp/ngx_wasmx_module-${WASMX_VERSION}" \
         --with-cc-opt="-I/opt/wasmtime-v${WASMTIME_VERSION}-x86_64-linux-c-api/include" \
         --with-ld-opt="-L/opt/wasmtime-v${WASMTIME_VERSION}-x86_64-linux-c-api/lib -lwasmtime -Wl,-rpath,/opt/wasmtime-v${WASMTIME_VERSION}-x86_64-linux-c-api/lib" \
    && make -j4 \
    && make install \
    && ln -sf /dev/stdout /var/log/nginx/access.log && ln -sf /dev/stderr /var/log/nginx/error.log \
    && mkdir -p /etc/nginx/wasm \
    && apt-get remove --purge --auto-remove -y gnupg1 build-essential libpcre2-dev libssl-dev zlib1g-dev \
    && rm -rf /tmp/*

COPY --from=sablier-proxywasm-builder /go/src/sablier/plugins/proxyasm/sablierproxywasm.wasm /etc/nginx/wasm/

WORKDIR /

CMD [ "nginx", "-g", "daemon off;" ]

