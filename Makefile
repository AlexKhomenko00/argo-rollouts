.PHONY: images

images:
	podman build --build-arg VERSION=good-v1 --build-arg MODE=good -t demo-app:good-v1 app
	podman build --build-arg VERSION=good-v2 --build-arg MODE=good -t demo-app:good-v2 app
	podman build --build-arg VERSION=bad-v1 --build-arg MODE=bad -t demo-app:bad-v1 app
