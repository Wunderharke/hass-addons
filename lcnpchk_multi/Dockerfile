ARG BASE_IMAGE=ghcr.io/home-assistant/base-debian:trixie@sha256:a7e1db1748f4b3c2d5c01d680f5f85ab32bfd3a0d320d1a9647e6a74e049ed9e

# All build tools run on the builder. No target executables run during the build.
FROM --platform=$BUILDPLATFORM ${BASE_IMAGE} AS prepare
ARG TARGETARCH
WORKDIR /build
SHELL ["/bin/bash", "-e", "-o", "pipefail", "-c"]

RUN apt-get update && apt-get install -y --no-install-recommends unzip

# Issendorff LCN-PCHK 3.2.2. Verify each vendor archive before extracting it.
RUN case "$TARGETARCH" in \
        amd64) id=8086; archive=lcnpchk322_debian64bit_dynamic.tar.gz; \
            digest=a6ff392eb3784585a74cbd09021b62078686ec75d32107eb9b24aad58a65a995 ;; \
        arm64) id=8088; archive=lcnpchk322_RaspBianJessy_dynamic.tar.gz; \
            digest=4a2b4a4245218295f2b28adc11aad42d5e3bf196502ddafa7fcd8a3e95f8991d ;; \
        *) echo "Unsupported target architecture: $TARGETARCH" >&2; exit 1 ;; \
    esac; \
    curl -fsSL --proto '=https' --retry 3 "https://www.lcn.eu/?wpdmdl=$id" -o pchk.zip; \
    echo "$digest  pchk.zip" | sha256sum -c -; \
    mkdir -p /out/lcnpchk/log; \
    unzip -p pchk.zip "$archive" | tar -xf - --no-same-owner -C /out/lcnpchk lcnpchk Data; \
    chmod 755 /out/lcnpchk/lcnpchk

# A 64-bit Pi can execute the 32-bit hard-float binary directly. Supply the
# armhf loader, its libraries and the matching build of WiringPi alongside S6.
RUN if [[ "$TARGETARCH" == arm64 ]]; then \
        dpkg --add-architecture armhf; \
        apt-get update; \
        install -d -o _apt packages; \
        cd packages; \
        apt-get download libc6:armhf libgcc-s1:armhf libstdc++6:armhf libcrypt1:armhf; \
        for package in *_armhf.deb; do dpkg-deb -x "$package" runtime; done; \
        libs=runtime/usr/lib/arm-linux-gnueabihf; \
        dest=/out/usr/lib/arm-linux-gnueabihf; \
        install -D "$libs/ld-linux-armhf.so.3" /out/usr/lib/ld-linux-armhf.so.3; \
        install -Dt "$dest" "$libs"/{libc.so.6,libm.so.6,libpthread.so.0,librt.so.1,libgcc_s.so.1,libstdc++.so.6,libcrypt.so.1}; \
        curl -fsSL --proto '=https' --retry 3 -o wiringpi.deb \
            https://github.com/WiringPi/WiringPi/releases/download/3.2/wiringpi_3.2_armhf.deb; \
        echo '22429dec16ee7f76399cbe73b0a8ab37c06ce4db54f818944c3f2d75c93b04ae  wiringpi.deb' | sha256sum -c -; \
        dpkg-deb -x wiringpi.deb wiringpi; \
        install wiringpi/usr/lib/libwiringPi.so.3.2 "$dest/libwiringPi.so"; \
    fi

FROM ${BASE_IMAGE}
WORKDIR /lcnpchk
ENV HOME=/data S6_BEHAVIOUR_IF_STAGE2_FAILS=2
COPY --from=prepare /out/ /
COPY rootfs/ /
