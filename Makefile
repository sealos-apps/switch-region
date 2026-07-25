HELM ?= helm
CHART_DIR ?= deploy/charts/switch-region
IMAGE ?= switch-region:dev
SEALOS ?= sealos
SEALOS_IMAGE ?= switch-region-cluster:dev
TARGETARCH ?= amd64
PLATFORMS ?= linux/amd64

.PHONY: docker-build sealos-cache sealos-build chart-lint chart-template chart-template-http chart-package deploy-verify

docker-build:
	docker buildx build --platform $(PLATFORMS) -f Dockerfile -t $(IMAGE) --load .

sealos-cache:
	cd deploy && $(SEALOS) registry save --registry-dir=registry_$(TARGETARCH) --arch $(TARGETARCH) .

sealos-build: sealos-cache
	docker buildx build --platform linux/$(TARGETARCH) -f deploy/Kubefile -t $(SEALOS_IMAGE) --load deploy

chart-lint:
	$(HELM) lint $(CHART_DIR)

chart-template:
	$(HELM) template desktop-switch-region $(CHART_DIR) --namespace sealos >/dev/null

chart-template-http:
	$(HELM) template desktop-switch-region $(CHART_DIR) --namespace sealos --set disableHttps=true --set httpPort=80 --set cloudPort=443 >/dev/null

chart-package:
	mkdir -p dist/charts
	$(HELM) package $(CHART_DIR) --destination dist/charts

deploy-verify: chart-lint chart-template chart-template-http chart-package
