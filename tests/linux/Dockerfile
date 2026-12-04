# The Linux image dui's tests run in: build tools, SDL3's build headers, a virtual X display with a
# window manager, software Vulkan (lavapipe), and Odin and Rust as mise.toml and resvg_ffi pin them.
FROM debian:trixie-slim
RUN apt-get update && apt-get install -y --no-install-recommends \
	build-essential clang lld cmake pkg-config curl ca-certificates git xz-utils unzip \
	libx11-dev libxext-dev libxrandr-dev libxcursor-dev libxfixes-dev libxi-dev libxss-dev libxtst-dev \
	libxkbcommon-dev libwayland-dev wayland-protocols libdecor-0-dev libdbus-1-dev libibus-1.0-dev \
	libegl-dev libdrm-dev libgbm-dev libudev-dev \
	xvfb openbox xdotool x11-utils imagemagick mesa-vulkan-drivers libvulkan1 glslang-tools \
	dbus dbus-x11 at-spi2-core fonts-dejavu-core fonts-noto-color-emoji \
	&& rm -rf /var/lib/apt/lists/*

ARG NU_VERSION=0.117.0
RUN curl -fsSL https://github.com/nushell/nushell/releases/download/${NU_VERSION}/nu-${NU_VERSION}-$(uname -m)-unknown-linux-gnu.tar.gz \
	| tar xz --strip-components=1 -C /usr/local/bin nu-${NU_VERSION}-$(uname -m)-unknown-linux-gnu/nu

ENV RUSTUP_HOME=/usr/local/rustup CARGO_HOME=/usr/local/cargo PATH=/usr/local/cargo/bin:/opt/odin:$PATH
ARG RUST_VERSION
RUN curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal --default-toolchain ${RUST_VERSION} \
	&& chmod -R a+w $RUSTUP_HOME $CARGO_HOME
ARG NAGA_VERSION
RUN cargo install --locked naga-cli --version ${NAGA_VERSION} && rm -rf $CARGO_HOME/registry

ARG ODIN_VERSION
RUN arch=$(uname -m | sed 's/aarch64/arm64/;s/x86_64/amd64/') \
	&& mkdir /opt/odin \
	&& curl -fsSL https://github.com/odin-lang/Odin/releases/download/${ODIN_VERSION}/odin-linux-${arch}-${ODIN_VERSION}.tar.gz \
	| tar xz --strip-components=1 -C /opt/odin

RUN apt-get update && apt-get install -y --no-install-recommends fonts-noto-core fonts-noto-cjk ffmpeg \
	&& rm -rf /var/lib/apt/lists/*

# llvmpipe starts a thread per core in every container; tests run many containers at once.
ENV LP_NUM_THREADS=2 XDG_RUNTIME_DIR=/tmp/xdg
WORKDIR /dui
