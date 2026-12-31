# Edge Unfucked — build helpers. Run from the repository root.
# Developer key lives OUTSIDE the repo: set DEV_KEY or use the default below.
DEV_KEY ?= $(HOME)/.garmin/developer_key.der
# Device folder: screen coordinates, fonts, resources and manifests live in app/devices/$(DEVICE);
# device-independent code lives in app/core.
DEVICE  ?= edge1050
DEVDIR  := app/devices/$(DEVICE)

# SDK location: SDK_HOME env var, else the one chosen in SDK Manager.
SDK_HOME ?= $(shell cat $(HOME)/.Garmin/ConnectIQ/current-sdk.cfg 2>/dev/null)
MONKEYC  := $(SDK_HOME)/bin/monkeyc
MONKEYDO := $(SDK_HOME)/bin/monkeydo
CONNECTIQ := $(SDK_HOME)/bin/connectiq

# Edge over MTP (gvfs). cp does not work on MTP mounts, so copy with `gio copy`.
# Override with DEVICE_APPS=mtp://<host>/Internal Storage/Garmin/Apps
MTP_HOST := $(notdir $(firstword $(wildcard /run/user/$(shell id -u)/gvfs/mtp:host=*)))
DEVICE_APPS ?= $(if $(MTP_HOST),mtp://$(subst mtp:host=,,$(MTP_HOST))/Internal Storage/Garmin/Apps)

SCREENS := route heart daylight
PRG_route := bin/EdgeUnfucked-Route.prg
PRG_heart := bin/EdgeUnfucked-Heart.prg
PRG_daylight := bin/EdgeUnfucked-Daylight.prg
DEMO_route := bin/EdgeUnfuckedDemo-Route.prg
DEMO_heart := bin/EdgeUnfuckedDemo-Heart.prg
DEMO_daylight := bin/EdgeUnfuckedDemo-Daylight.prg

# Route GPX baked into the builds (profile + elevation shape). Normal builds bake nothing unless GPX= is given;
# demo builds default to the synthetic demo route.
GPX ?=
DEMO_GPX := tools/testdata/demo.gpx
ROUTE_RES := gen/route/strings/route_profile.xml
DEMO_RES  := gen/route/strings/demo_scenario.xml
SERVER_SRC := gen/route/source/ServerConfig.mc
# Route server baked into the builds; the Edge pairs itself (QR + code on the setup screen). Override with
# SERVER_URL=https://host, or SERVER_URL= (empty) to build with the network feature off.
SERVER_URL ?= https://edge-unfucked.up.railway.app
RELEASE_DIR := release
# Demo scenario (only used by demo builds): loop | setup | setup-wait | setup-error | setup-phone | setup-paired | skipped-paired | waiting | waiting-phone | skipped | noprofile |
# steps-phone | steps-code | steps-done | steps-upload | steps-error | steps-gps | steps-course | steps-away | steps-upload-new | steps-waiting-new | steps-match |
# route:0.47 | route:0.08 (early ride) | minmax-big | off | noroute | small:0.45
DEMO ?= loop

.PHONY: all check check-device release store route-resource fonts test test-py test-mc clean build-all demo-all sideload-all sideload-demo-all \
        $(SCREENS) $(addprefix demo-,$(SCREENS)) $(addprefix sideload-,$(SCREENS)) $(addprefix sim-demo-,$(SCREENS))
all: build-all

check:
	@test -n "$(SDK_HOME)" -a -x "$(MONKEYC)" || { echo "Connect IQ SDK not found (set SDK_HOME)"; exit 1; }
	@test -f "$(DEV_KEY)" || { echo "Developer key not found: $(DEV_KEY)"; exit 1; }

# Generated resources, always regenerated (cheap) so a changed/removed GPX is never stale. $(1) = GPX to bake (may be empty).
define RESOURCES
@mkdir -p gen/route/strings
@python3 tools/gen_server_config.py $(SERVER_SRC) "$(strip $(SERVER_URL))"
@printf '<resources>\n    <string id="DemoScenario">$(DEMO)</string>\n</resources>\n' > $(DEMO_RES)
@if [ -z "$(strip $(1))" ]; then \
    printf '<resources>\n    <string id="RouteProfile">none</string>\n    <string id="RouteElevation">none</string>\n</resources>\n' > $(ROUTE_RES); \
    echo "No GPX given: building without a route profile (ascent remaining shows --, no elevation graphic)"; \
else \
    test -f "$(1)" || { echo "GPX not found: $(1)"; exit 1; }; \
    python3 tools/gpx2profile.py "$(1)" --resource-xml $(ROUTE_RES) > /dev/null; \
fi
endef

route-resource:
	$(call RESOURCES,$(GPX))

# Fonts (Barlow, OFL) are pre-rendered into $(DEVDIR)/resources/fonts/ (committed); re-run only when changing sizes/charsets.
fonts:
	python3 tools/mkfont.py

# ---- builds: make route | heart | daylight | build-all  (demo-<screen> / demo-all for the demo builds)
define BUILD
$(1): check
	$$(call RESOURCES,$$(GPX))
	@mkdir -p bin
	$$(MONKEYC) -f $$(DEVDIR)/$(1).jungle -d $$(DEVICE) -o $$(PRG_$(1)) -y $$(DEV_KEY) -w -l 2 -O 3z

demo-$(1): check
	$$(call RESOURCES,$$(or $$(strip $$(GPX)),$$(DEMO_GPX)))
	@mkdir -p bin
	$$(MONKEYC) -f $$(DEVDIR)/$(1)-demo.jungle -d $$(DEVICE) -o $$(DEMO_$(1)) -y $$(DEV_KEY) -w -l 2 -O 3z

sideload-$(1): $(1)
	@test -n "$$(DEVICE_APPS)" || { echo "Edge not mounted via MTP; see README (or set DEVICE_APPS)"; exit 1; }
	gio copy $$(PRG_$(1)) "$$(DEVICE_APPS)/"

sim-demo-$(1): demo-$(1)
	$$(CONNECTIQ) &
	sleep 3
	$$(MONKEYDO) $$(DEMO_$(1)) $$(DEVICE)
endef
$(foreach s,$(SCREENS),$(eval $(call BUILD,$(s))))

# ---- Varia test field (docs/varia-test.md): never part of build-all, release or store
.PHONY: varia demo-varia sideload-varia
varia: check
	@mkdir -p bin
	$(MONKEYC) -f $(DEVDIR)/varia.jungle -d $(DEVICE) -o bin/VariaTest.prg -y $(DEV_KEY) -w -l 2 -O 3z
demo-varia: check
	@mkdir -p bin
	$(MONKEYC) -f $(DEVDIR)/varia-demo.jungle -d $(DEVICE) -o bin/VariaTestDemo.prg -y $(DEV_KEY) -w -l 2 -O 3z
sideload-varia: varia
	@test -n "$(DEVICE_APPS)" || { echo "Edge not mounted via MTP; see README (or set DEVICE_APPS)"; exit 1; }
	gio copy bin/VariaTest.prg "$(DEVICE_APPS)/"

# ---- the watch app that keeps the courses of the phone app on an Epix Gen 2 (docs/research/course-cleanup.md): not in build-all, release or store
WATCH ?= epix2
.PHONY: courses sideload-courses
courses: check
	@mkdir -p bin
	$(MONKEYC) -f app/watch/courses.jungle -d $(WATCH) -o bin/UnfuckedCourses.prg -y $(DEV_KEY) -w -l 2 -O 3z
# WATCH_APPS=mtp://<host>/Internal Storage/GARMIN/Apps ; plug in only the watch, not the Edge
sideload-courses: courses
	@test -n "$(MTP_HOST)$(WATCH_APPS)" || { echo "Watch not mounted via MTP (or set WATCH_APPS)"; exit 1; }
	@if [ -n "$(WATCH_APPS)" ]; then to="$(WATCH_APPS)"; else \
	    for d in GARMIN/Apps GARMIN/APPS Garmin/Apps; do \
	        t="mtp://$(subst mtp:host=,,$(MTP_HOST))/Internal Storage/$$d"; \
	        if gio info "$$t" >/dev/null 2>&1; then to="$$t"; break; fi; \
	    done; fi; \
	test -n "$$to" || { echo "No Apps folder found, set WATCH_APPS"; exit 1; }; \
	echo "Copying to $$to"; gio copy bin/UnfuckedCourses.prg "$$to/"

build-all: $(SCREENS)
demo-all: $(addprefix demo-,$(SCREENS))
sideload-all: $(addprefix sideload-,$(SCREENS))
sideload-demo-all: demo-all
	@test -n "$(DEVICE_APPS)" || { echo "Edge not mounted via MTP; see README (or set DEVICE_APPS)"; exit 1; }
	gio copy $(DEMO_route) "$(DEVICE_APPS)/"
	gio copy $(DEMO_heart) "$(DEVICE_APPS)/"
	gio copy $(DEMO_daylight) "$(DEVICE_APPS)/"

# ---- release: public builds for the Connect IQ Store / sharing. SERVER_URL must be https; data/ and GPX= are ignored
# (no baked route, no demo code). tools/release_check.py verifies the result.
release: check
	@test -n "$(strip $(SERVER_URL))" || { echo "make release needs a non-empty SERVER_URL=https://host"; exit 1; }
	@case "$(SERVER_URL)" in https://*) ;; *) echo "SERVER_URL must start with https://"; exit 1;; esac
	$(call RESOURCES,)
	@mkdir -p $(RELEASE_DIR)
	$(foreach s,$(SCREENS),$(MONKEYC) -f $(DEVDIR)/$(s).jungle -d $(DEVICE) -o $(RELEASE_DIR)/$(notdir $(PRG_$(s))) -y $(DEV_KEY) -r -w -l 2 -O 3z &&) true
	python3 tools/release_check.py $(SERVER_SRC) $(ROUTE_RES) $(RELEASE_DIR)/EdgeUnfucked-*.prg

# Connect IQ Store packages (.iq), from the same checked sources as `release`.
store: release
	$(foreach s,$(SCREENS),$(MONKEYC) -e -r -f $(DEVDIR)/$(s).jungle -o $(RELEASE_DIR)/$(notdir $(PRG_$(s):.prg=.iq)) -y $(DEV_KEY) -w -l 2 -O 3z &&) true

# ---- tests: Python (gpx2profile) + Monkey C unit tests on the simulator (headless under Xvfb if no DISPLAY)
test: test-py test-mc
test-py:
	python3 tools/test_gpx2profile.py
	python3 tools/test_check_device.py
# Tests and demo builds never talk to the server: they get an empty URL whatever SERVER_URL says.
test-mc: override SERVER_URL :=
$(addprefix demo-,$(SCREENS)) sideload-demo-all: override SERVER_URL :=
test-mc: check
	$(call RESOURCES,$(GPX))
	@mkdir -p bin
	$(MONKEYC) -f $(DEVDIR)/test.jungle -d $(DEVICE) -o bin/test.prg -y $(DEV_KEY) -w -l 2 -O 3z -t
	SDK_HOME=$(SDK_HOME) bash tools/run_mc_tests.sh bin/test.prg $(DEVICE)

# Which build is installed on the Edge? Reads Garmin/Apps/OUT.BIN (state after the last restart / unplug). Optional: OUT=path/to/OUT.BIN
check-device:
	python3 tools/check_device.py $(OUT)

clean:
	rm -r bin gen

# ---- Route server: FastAPI in server/, local venv.
.PHONY: server-venv server-test server-run
server-venv:
	@test -x server/.venv/bin/pytest || { python3 -m venv server/.venv && server/.venv/bin/pip install -q -r server/requirements-dev.txt; }
server-test: server-venv
	cd server && .venv/bin/pytest -q
server-run: server-venv
	cd server && if [ -f .env ]; then set -a && . ./.env && set +a; fi && .venv/bin/uvicorn main:app --host 127.0.0.1 --port $${PORT:-8000}
