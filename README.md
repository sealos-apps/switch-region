# Switch Region

Switch Region is a small static redirect service for Sealos Cloud region selection. It stores the last selected region in browser local storage and redirects traffic to the selected region domain.

## Runtime Image

Build the Nginx runtime image:

```bash
make docker-build
```

The image serves `index.html` and loads `runtime-config.js` at runtime. The Helm chart replaces `runtime-config.js` with a ConfigMap so region settings can change without rebuilding the runtime image.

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

## Sealos Image

The Sealos image is built from `deploy/Kubefile`. It packages the chart, install entrypoint, and cached runtime images for each target architecture.
