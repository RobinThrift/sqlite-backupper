FROM --platform=$BUILDPLATFORM tonistiigi/xx AS xx

FROM --platform=$BUILDPLATFORM alpine:3.22 AS sqlite-builder

COPY --from=xx / /

RUN apk upgrade && apk add --no-cache curl clang lld make tcl

ARG TARGETPLATFORM
RUN xx-apk add --no-cache musl-dev build-base clang && \
    curl -L https://sqlite.org/2025/sqlite-src-3500400.zip -o /tmp/sqlite-src-3500400.zip && \
    unzip /tmp/sqlite-src-3500400.zip -d /tmp/sqlite3 && \
    mv /tmp/sqlite3/sqlite-src-3500400 /sqlite3

WORKDIR /sqlite3

RUN xx-clang --print-target-triple && xx-clang --setup-target-triple

RUN LDFLAGS="-static" CC=xx-clang ./configure && \
    make sqlite3_rsync && \
    xx-verify --static sqlite3_rsync

FROM --platform=$BUILDPLATFORM golang:1.25.0-alpine3.21 AS builder

RUN apk update && apk upgrade && apk add --no-cache curl git bash

COPY ./.scripts/install-just.sh /install-just.sh
RUN /install-just.sh --dest /usr/local/bin && just --version

COPY . /sqlite-backupper
COPY .git /sqlite-backupper/.git

WORKDIR /sqlite-backupper

ARG VERSION TARGETOS TARGETARCH
RUN --mount=type=cache,target=/root/.cache/go-build \
    --mount=type=cache,target=/go/pkg \
    GOOS=$TARGETOS GOARCH=$TARGETARCH CGO_ENABLED=0 \
    GO_LDFLAGS="-s -w" GO_BUILD_FLAGS="-trimpath" VERSION=$VERSION \
    just build


FROM cgr.dev/chainguard/bash

LABEL org.opencontainers.image.source=https://github.com/RobinThrift/sqlite-backupper

# Create a nonroot user to copy
RUN echo "nobody:*:65534:65534:nobody:/_nonexistent:/bin/false" > /etc/passwd.nonroot

COPY --from=builder /sqlite-backupper/build/sqlite-backupper /sqlite-backupper
COPY --from=sqlite-builder --chown=nobody:nobody /sqlite3/sqlite3_rsync /sqlite3_rsync

USER nobody

ENTRYPOINT []

CMD ["/sqlite-backupper"]
