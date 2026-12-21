# SAM BuildMethod: makefile. Copies only the package and the approval file, then installs pinned runtime deps.
# Each target first refuses an empty ARTIFACTS_DIR, so no path below can fall back to / or the repo.
define build
	test -n "$(ARTIFACTS_DIR)"
	mkdir -p "$(ARTIFACTS_DIR)/config" "$(ARTIFACTS_DIR)/brevhjelp_proxy"
	cp -R brevhjelp_proxy/. "$(ARTIFACTS_DIR)/brevhjelp_proxy/"
	find "$(ARTIFACTS_DIR)/brevhjelp_proxy" -name __pycache__ -prune -exec rm -rf {} +
	cp config/approval.json "$(ARTIFACTS_DIR)/config/approval.json"
	python3 -m pip install --require-hashes --no-deps -r requirements.txt -t "$(ARTIFACTS_DIR)"
endef

build-ExplainFunction:
	$(call build)

build-CanaryFaultFunction:
	$(call build)
