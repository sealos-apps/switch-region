# Switch Region

Switch Region is a small static redirect service for Sealos Cloud region selection. It stores the last selected region in browser local storage and redirects traffic to the selected region domain.

## Runtime Image

Build the Nginx runtime image:

```bash
make docker-build
```

The image serves `index.html` and loads `runtime-config.js` at runtime. The Helm chart replaces `runtime-config.js` with a ConfigMap so region settings can change without rebuilding the runtime image.
The runtime also exposes `GET /healthz` for Kubernetes probes and returns a small JSON readiness signal with `Cache-Control: no-store`.

## Helm Chart

Render and verify the chart:

```bash
make deploy-verify
```

Key chart values:

- `switchRegion.defaultRegion`: fallback region domain.
- `switchRegion.regionMap`: allowed `regionId` to domain mapping.
- `ingress.host`: explicit switch-region host. If empty, the chart uses `ingress.hostPrefix.cloudDomain`.
- `image.repository` and `image.tag`: runtime image to deploy.
- `disableHttps`, `httpPort`, and `cloudPort`: Sealos external URL settings used by the runtime redirect config.

## Sealos Image

The Sealos image is built from `deploy/Kubefile`. It packages the chart, install entrypoint, and cached runtime images for each target architecture.

Build a local Sealos image after the runtime image is available to `sealos registry save`:

```bash
make sealos-build
```

GitHub Actions publishes:

- `ghcr.io/sealos-apps/switch-region/switch-region`
- `ghcr.io/sealos-apps/switch-region/switch-region-cluster`

After the first GHCR publish, set both packages to public visibility before using them in public Sealos installs.
