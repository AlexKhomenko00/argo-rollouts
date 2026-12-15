# Argo Rollouts canary demo

A local demo of canary releases with Argo Rollouts. It runs on kind with
rootless podman, uses Argo CD for GitOps with Gitea in the cluster as the git
remote, and Traefik (Gateway API) for ingress. A small Go app has three image
tags: two that work and one that fails.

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
| VictoriaMetrics | <http://localhost:8428/vmui> | |

When `kubectl -n argocd get applications` shows Synced and Healthy, the
cluster is ready. To remove everything, run `make down`.

## How it fits together

`make up` does this, in order:

1. Creates the kind cluster `rollouts` from `k8s/bootstrap/kind.yaml`.
2. Builds the three app images with podman and loads them into the node
   (`make load`). There is no registry, so manifests use
   `localhost/demo-app:<tag>` with `imagePullPolicy: IfNotPresent`.
3. Installs Gitea (`k8s/bootstrap/gitea.yaml`) and Argo CD
   (`k8s/bootstrap/argocd/`), then creates the Gitea admin user.
4. Pushes this checkout to Gitea.
5. Applies `k8s/bootstrap/root.yaml`, the root Application.

From then on Argo CD works from the Gitea copy of the repo, so commit and push
to Gitea to change anything. After changing the app code, run `make load`.

The root Application watches `k8s/applications/`, so each file there is a child
Application (app-of-apps). Argo CD polls git every 15s.

| App | Installs | Wave |
| --- | --- | --- |
| `gateway-api` | Gateway API standard CRDs, `v1.7.0` | -2 |
| `traefik` | Traefik chart `43.1.0` with a Gateway, NodePort 30000 | -1 |
| `victoria-metrics` | VictoriaMetrics single-node chart `0.53.0`, NodePort 30428 | -1 |
| `argo-rollouts` | Argo Rollouts chart `2.44.1` with the Gateway API plugin `v0.18.0` | -1 |

- Waves order the sync: CRDs first, then the Gateway.
  Argo CD does not check child Application health by default, so
  `k8s/bootstrap/argocd/` patches `argocd-cm` with the health check from the
  Argo CD docs.
- Traefik access logs are on: `kubectl -n traefik logs deploy/traefik -f`.
- VictoriaMetrics scrapes every pod annotated `prometheus.io/scrape: "true"`
  every 5s, on the port from `prometheus.io/port`, and keeps pod labels so
  canary pods can be told apart later.
- Argo Rollouts adds the `Rollout` resource. Its Gateway API plugin
  (`argoproj-labs/gatewayAPI`, linux-arm64 binary) edits the backend weights of
  an HTTPRoute. Nothing uses it yet.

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
k8s/bootstrap/        kind config, Gitea, Argo CD install, root Application
k8s/applications/     child Applications
Makefile              up, down, images, load
```

## Ports

From `k8s/bootstrap/kind.yaml`, bound to 127.0.0.1:

| Host port | Node port | What |
| --- | --- | --- |
| 3000 | 30300 | Gitea |
| 8080 | 30080 | Argo CD |
| 8000 | 30000 | Traefik |
| 8428 | 30428 | VictoriaMetrics |

## Coming next

- The demo app as a canary Rollout, released from a separate Gitea repo
- Fortio to generate load
- An AnalysisTemplate that checks the error rate in VictoriaMetrics
- Failure demo: release `bad-v1`, the canary aborts, traffic goes back to
  stable, and Argo CD shows Synced and Degraded until git is fixed
