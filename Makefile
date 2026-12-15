export KIND_EXPERIMENTAL_PROVIDER = podman

CLUSTER = rollouts
TAGS = good-v1 good-v2 bad-v1
GITEA_USER = gitea
GITEA_PASSWORD = gitea12345
GITEA = http://$(GITEA_USER):$(GITEA_PASSWORD)@localhost:3000/$(GITEA_USER)
GIT = git -c user.name=demo -c user.email=demo@example.com

.PHONY: up down release images load

up:
	kind create cluster --config k8s/bootstrap/kind.yaml
	$(MAKE) load
	kubectl apply -f k8s/bootstrap/gitea.yaml
	kubectl apply --server-side -k k8s/bootstrap/argocd/
	kubectl -n gitea rollout status deploy/gitea --timeout=300s
	kubectl -n gitea exec deploy/gitea -- gitea admin user create --admin --username $(GITEA_USER) --password $(GITEA_PASSWORD) --email $(GITEA_USER)@example.com --must-change-password=false
	git push $(GITEA)/argo-rollouts.git HEAD:main
	d=$$(mktemp -d) && \
	cp k8s/releases/kustomization.yaml $$d && \
	git -C $$d init -q -b main && \
	git -C $$d add . && \
	$(GIT) -C $$d commit -q -m "Release good-v1" && \
	git -C $$d push -q $(GITEA)/releases.git main && \
	rm -rf $$d
	kubectl -n argocd rollout status deploy,statefulset --timeout=300s
	kubectl apply -f k8s/bootstrap/root.yaml
	@echo "Argo CD:         http://localhost:8080 (admin / 12345)"
	@echo "Gitea:           http://localhost:3000 ($(GITEA_USER) / $(GITEA_PASSWORD))"
	@echo "Demo app:        http://localhost:8000"
	@echo "VictoriaMetrics: http://localhost:8428/vmui"

down:
	kind delete cluster --name $(CLUSTER)

release:
	@test -n "$(TAG)" || { echo "usage: make release TAG=<tag>"; exit 1; }
	d=$$(mktemp -d) && \
	git clone -q $(GITEA)/releases.git $$d && \
	sed -i 's/newTag:.*/newTag: $(TAG)/' $$d/kustomization.yaml && \
	$(GIT) -C $$d commit -q -am "Release $(TAG)" && \
	git -C $$d push -q origin main && \
	rm -rf $$d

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
