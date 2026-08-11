SHELL := /usr/bin/env bash

.PHONY: bootstrap validate prepare pull start stop restart status logs smoke

bootstrap:
	./scripts/bootstrap-overlays.sh

validate:
	./scripts/validate.sh

prepare:
	./scripts/prepare-models.sh assistant

pull:
	./scripts/pull.sh

start: bootstrap
	./scripts/start.sh

stop:
	./scripts/stop.sh

restart: stop start

status:
	./scripts/status.sh

logs:
	./scripts/logs.sh

smoke:
	./scripts/smoke.sh
