ARG BASE_IMAGE=ghcr.io/home-assistant/base-debian:trixie@sha256:a7e1db1748f4b3c2d5c01d680f5f85ab32bfd3a0d320d1a9647e6a74e049ed9e

# Run only builder-native tools. The image is assembled locally by Supervisor.
FROM --platform=$BUILDPLATFORM ${BASE_IMAGE} AS prepare
ARG TARGETARCH
WORKDIR /build
COPY prepare.sh armhf.sha256 ./
RUN bash prepare.sh "$TARGETARCH"

FROM ${BASE_IMAGE}
WORKDIR /lcnpchk
ENV HOME=/data S6_BEHAVIOUR_IF_STAGE2_FAILS=2
COPY --from=prepare /out/ /
COPY rootfs/ /
