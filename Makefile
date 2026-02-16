MAKEFLAGS += --no-builtin-rules --no-builtin-variables
.DELETE_ON_ERROR:
.SECONDEXPANSION:
FORCE:

# Pass "DEBUG=" to `make` to disable debug logging flags
DEBUG=_debug

# This Python script parses the pio config JSON to identify build targets
define PREPROCESS_SCRIPT
from collections import defaultdict
import json
from pathlib import Path
import re
from subprocess import run

targets = run(["pio", "project", "config", "--json-output"], check=True, capture_output=True)

# Try to rectify the terribly-formatted JSON output from pio
raw = {target:{v[0]:v[1] for v in options} for target,options in json.loads(targets.stdout)}

# Find every platform by inspecting every target
platforms = defaultdict(list)
for target, options in raw.items():
   if "build_flags" not in options:
      continue
   if isinstance(options["build_flags"], str):
      continue
   flags = " ".join(options["build_flags"])
   m = re.search(r"\s(\w+_PLATFORM)\s", flags)
   if not m:
      continue
   platform = m.group(0).strip()
   platforms[platform].append(target.removeprefix("env:"))

output = Path("out/")
output.mkdir(parents=True, exist_ok=True)
for platform, targets in platforms.items():
   (output/f"{platform}.list").write_text(" ".join(targets))
endef
_ := $(shell python3 -c '${PREPROCESS_SCRIPT}')

# $1: original file to store as artifact
# $2: artifact name
define store_artifact
	$(eval git_describe=$(shell git describe --all --long --dirty | tr '/' '_'))
	$(eval full_fname=$2_${git_describe}${DEBUG}$(suffix $1))
	cp $1 out/${full_fname}
	ln -sf ${full_fname} out/$2$(suffix $1)
endef

ALL_PLATFORM_LISTS := $(wildcard out/*_PLATFORM.list))
all-firmwares := $(foreach lst,${ALL_PLATFORM_LISTS},$(file <$(lst)))

ESP32: $(file <out/ESP32_PLATFORM.list)
$(file <out/ESP32_PLATFORM.list): % : out/%.bin
$(foreach tgt,$(file <out/ESP32_PLATFORM.list),out/$(tgt).bin): out/%.bin : FORCE
	pio run -e $*
	pio run -t mergebin -e $*
	$(call store_artifact, .pio/build/$*/firmware.bin,$*)
	$(call store_artifact, .pio/build/$*/firmware-merged.bin,$*-merged)

NRF52: $(file <out/NRF52_PLATFORM.list)
$(file <out/NRF52_PLATFORM.list): % : out/%.uf2
$(foreach tgt,$(file <out/NRF52_PLATFORM.list),out/$(tgt).uf2): out/%.uf2 : FORCE
	pio run -e $*
	python3 bin/uf2conv/uf2conv.py .pio/build/$1/firmware.hex -c -o .pio/build/$1/firmware.uf2 -f 0xADA52840
	$(call store_artifact, .pio/build/$*/firmware.uf2,$*)
	$(call store_artifact, .pio/build/$*/firmware.zip,$*)

STM32: $(file <out/STM32_PLATFORM.list)
$(file <out/STM32_PLATFORM.list): % : out/%.bin
$(foreach tgt,$(file <out/STM32_PLATFORM.list),out/$(tgt).bin): out/%.bin : FORCE
	pio run -e $*
	$(call store_artifact, .pio/build/$*/firmware.bin,$*)
	$(call store_artifact, .pio/build/$*/firmware.hex,$*)

RP2040: $(file <out/RP2040_PLATFORM.list)
$(file <out/RP2040_PLATFORM.list): % : out/%.bin
$(foreach tgt,$(file <out/RP2040_PLATFORM.list),out/$(tgt).bin): out/%.bin : FORCE
	pio run -e $*
	$(call store_artifact, .pio/build/$*/firmware.bin,$*)
	$(call store_artifact, .pio/build/$*/firmware.hex,$*)

companion-firmwares: $(filter %_companion_radio_usb %_companion_radio_ble,$(all-firmwares))
repeater-firmwares: $(filter %_repeater,$(all-firmwares))
room-server-firmwares: $(filter %_room_server,$(all-firmwares))

# Map $(findstring) against the Cartesian product of the input list and search list.
# This yields all elements in the input list that have at least one hit in the search list.
# $1: input list
# $2: search list
define product_findstring
	$(foreach input,$1,$(foreach srch,$2,$(if $(findstring $(srch),$(input)),$(input))))
endef

# Use SECONDEXPANSION to resolve wildcard goals (anything given with * on BOTH
# ends) and filter against $(all-firmwares)
WILDCARD_GOALS := $(foreach g,$(MAKECMDGOALS),$(if $(patsubst *%*,,$(g)),,$(g)))
$(WILDCARD_GOALS): $$(call product_findstring,$(all-firmwares),$(patsubst *%*,%,$(WILDCARD_GOALS)))

all: $(all-firmwares)

clean:
	rm -rf out/* .pio/build
