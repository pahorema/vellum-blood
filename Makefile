# The studio itself is Blood. This target provisions Blood UI's Linux SDK
# without installing to /usr/local or changing a shared package cache.
SDK := $(CURDIR)/build/wgpu
ARCHIVE := build/wgpu-linux-aarch64-release.zip
SDK_URL := https://github.com/gfx-rs/wgpu-native/releases/download/v29.0.1.1/wgpu-linux-aarch64-release.zip
SDK_SHA := 015fcdf1dbae82e614a783cc38017e5399ae0927a889fe9b69c9b664bc61b47a
NATIVE := BLOOD_CPU=native BLOOD_CC="$(CURDIR)/tools/wgpu-clang" bwrap --bind / / --dev-bind /dev /dev --proc /proc --ro-bind "$(SDK)/include" /usr/local/include --ro-bind "$(SDK)/lib" /usr/local/lib -- blood

.PHONY: all run check test install
all: build/vellum build/vellum.desktop
run: build/vellum
	./build/vellum
check: $(SDK)/.ready
	$(NATIVE) check
	$(NATIVE) lint
test: $(SDK)/.ready
	$(NATIVE) test --engine native --skip-tag models

build/vellum: $(wildcard src/*.blood src/*/*.blood) package.blood package.lock tools/wgpu-clang $(SDK)/.ready
	$(NATIVE) build --opt 3 -o $@

build/vellum.desktop: assets/vellum.svg Makefile
	mkdir -p build
	printf '%s\n' '[Desktop Entry]' 'Type=Application' 'Name=Vellum' 'Comment=Local image generation and editing' 'Exec="$(CURDIR)/build/vellum"' 'Path=$(CURDIR)' 'Icon=$(CURDIR)/assets/vellum.svg' 'Terminal=false' 'Categories=Graphics;2DGraphics;RasterGraphics;' 'StartupWMClass=vellum' > $@

XDG_DATA_HOME ?= $(HOME)/.local/share
install: all
	desktop-file-validate build/vellum.desktop
	install -Dm644 build/vellum.desktop "$(XDG_DATA_HOME)/applications/vellum.desktop"

$(ARCHIVE):
	mkdir -p build
	curl -fL --retry 3 $(SDK_URL) -o $@.part
	mv $@.part $@

# Borealis advertises conformanceVersion 0.0.0.0. Opt into the adapter via
# wgpu-native v29's instance flags. The UI host requests the SDK default and
# does not ask wgpu to read environment overrides. Scope to this SDK only.
$(SDK)/.ready: $(ARCHIVE) Makefile
	echo '$(SDK_SHA)  $(ARCHIVE)' | sha256sum -c -
	unzip -oq $(ARCHIVE) 'include/*' 'lib/libwgpu_native.so' -d "$(SDK)"
	printf '%s\n' '' '#undef WGPU_INSTANCE_DESCRIPTOR_INIT' '#define WGPU_INSTANCE_DESCRIPTOR_INIT ((WGPUInstanceDescriptor){.nextInChain = &((WGPUInstanceExtras){.chain.sType = WGPUSType_InstanceExtras, .backends = WGPUInstanceBackend_Vulkan, .flags = WGPUInstanceFlag_AllowUnderlyingNoncompliantAdapter}).chain})' >> "$(SDK)/include/webgpu/wgpu.h"
	touch $@
