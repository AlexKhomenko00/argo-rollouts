# Argo Rollouts canary demo

A local demo of canary releases with Argo Rollouts. It runs on kind with
rootless podman and uses Argo CD for GitOps with Gitea in the cluster as the git
remote. A small Go app has three image tags: two that work and one that fails.

## Requirements

- podman (rootless, cgroups v2), kind, kubectl, make

## Quick start

```sh
make up
```

At the end it prints the URLs and logins:

| Service | URL | Login |
| --- | --- | --- |
| Argo CD | <http://localhost:8080> | `admin` / `12345` |
| Gitea | <http://localhost:3000> | `gitea` / `gitea12345` |

When `kubectl -n argocd get pods` shows all pods Ready, Argo CD is up. To remove
everything, run `make down`.

## How it fits together

`make up` does this, in order:

1. Creates the kind cluster `rollouts` from `k8s/bootstrap/kind.yaml`.
2. Builds the three app images with podman and loads them into the node
   (`make load`). There is no registry, so manifests use
   `localhost/demo-app:<tag>` with `imagePullPolicy: IfNotPresent`.
3. Installs Gitea (`k8s/bootstrap/gitea.yaml`) and Argo CD
   (`k8s/bootstrap/argocd/`), then creates the Gitea admin user.
4. Waits for Argo CD.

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
k8s/bootstrap/        kind config, Gitea, Argo CD install
Makefile              up, down, images, load
```

## Ports

From `k8s/bootstrap/kind.yaml`, bound to 127.0.0.1:

| Host port | Node port | What |
| --- | --- | --- |
| 3000 | 30300 | Gitea |
| 8080 | 30080 | Argo CD |
| 8000 | 30000 | Traefik, not installed yet |

## Coming next

- App-of-apps with Gateway API and Traefik
- VictoriaMetrics scraping annotated pods
- Argo Rollouts with the Gateway API plugin
- The demo app as a canary Rollout, released from a separate Gitea repo
- Fortio to generate load
- An AnalysisTemplate that checks the error rate in VictoriaMetrics
- Failure demo: release `bad-v1`, the canary aborts, traffic goes back to
  stable, and Argo CD shows Synced and Degraded until git is fixed
