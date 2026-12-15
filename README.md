# Argo Rollouts canary demo

A small Go app with three image tags: two that work and one that fails. It is
the base of a local demo of canary releases with Argo Rollouts.

## Requirements

- podman (rootless, cgroups v2), make

## Quick start

```sh
make images
```

This builds `demo-app:good-v1`, `demo-app:good-v2` and `demo-app:bad-v1` with
podman. Go is not needed, the app is built inside the image.

## The demo app

| Path | Behaviour |
| --- | --- |
| `/` | Returns the version as plain text, for example `good-v1` |
| `/healthz` | Always 200 |
| `/metrics` | Prometheus metrics for `/`: `http_requests_total{code}` and `http_request_duration_seconds` |

Version and mode are set at build time:

| Tag | Behaviour |
| --- | --- |
| `good-v1` | Stable, always 200 |
| `good-v2` | New version that works, always 200 |
| `bad-v1` | New version that returns 500 on about 30% of `/` requests |

## Repo layout

```text
app/                  Go app and Containerfile
Makefile              images
```

## Coming next

- A kind cluster with Gitea and Argo CD
- App-of-apps with Gateway API and Traefik
- VictoriaMetrics scraping annotated pods
- Argo Rollouts with the Gateway API plugin
- The demo app as a canary Rollout, released from a separate Gitea repo
- Fortio to generate load
- An AnalysisTemplate that checks the error rate in VictoriaMetrics
- Failure demo: release `bad-v1`, the canary aborts, traffic goes back to
  stable, and Argo CD shows Synced and Degraded until git is fixed
