# SAM BuildMethod: makefile. Copies only the package and the approval file, then installs pinned runtime deps.
define build
	mkdir -p $(ARTIFACTS_DIR)/config
	cp -R brevhjelp_proxy $(ARTIFACTS_DIR)/brevhjelp_proxy
	find $(ARTIFACTS_DIR)/brevhjelp_proxy -name __pycache__ -prune -exec rm -rf {} +
	cp config/approval.json $(ARTIFACTS_DIR)/config/approval.json
	python3 -m pip install --require-hashes --no-deps -r requirements.txt -t $(ARTIFACTS_DIR)
endef

build-ExplainFunction:
	$(call build)

build-CanaryFaultFunction:
	$(call build)
