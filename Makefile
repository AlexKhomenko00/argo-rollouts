export KIND_EXPERIMENTAL_PROVIDER = podman

CLUSTER = rollouts
TAGS = good-v1 good-v2 bad-v1
GITEA_USER = gitea
GITEA_PASSWORD = gitea12345
GITEA = http://$(GITEA_USER):$(GITEA_PASSWORD)@localhost:3000/$(GITEA_USER)

.PHONY: up down images load

up:
	kind create cluster --config k8s/bootstrap/kind.yaml
	$(MAKE) load
	kubectl apply -f k8s/bootstrap/gitea.yaml
	kubectl apply --server-side -k k8s/bootstrap/argocd/
	kubectl -n gitea rollout status deploy/gitea --timeout=300s
	kubectl -n gitea exec deploy/gitea -- gitea admin user create --admin --username $(GITEA_USER) --password $(GITEA_PASSWORD) --email $(GITEA_USER)@example.com --must-change-password=false
	git push $(GITEA)/argo-rollouts.git HEAD:main
	kubectl -n argocd rollout status deploy,statefulset --timeout=300s
	kubectl apply -f k8s/bootstrap/root.yaml
	@echo "Argo CD:         http://localhost:8080 (admin / 12345)"
	@echo "Gitea:           http://localhost:3000 ($(GITEA_USER) / $(GITEA_PASSWORD))"
	@echo "VictoriaMetrics: http://localhost:8428/vmui"

down:
	kind delete cluster --name $(CLUSTER)

images:
	podman build --build-arg VERSION=good-v1 --build-arg MODE=good -t demo-app:good-v1 app
	podman build --build-arg VERSION=good-v2 --build-arg MODE=good -t demo-app:good-v2 app
	podman build --build-arg VERSION=bad-v1 --build-arg MODE=bad -t demo-app:bad-v1 app

load:
	$(MAKE) images
	for tag in $(TAGS); do \
		podman save -o /tmp/demo-app-$$tag.tar localhost/demo-app:$$tag && \
		kind load image-archive /tmp/demo-app-$$tag.tar --name $(CLUSTER) && \
		rm /tmp/demo-app-$$tag.tar || exit 1; \
	done
