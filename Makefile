.DEFAULT_GOAL := help
PLAYBOOK := ansible-playbook site.yml
TEST_IMAGE ?= ubuntu:26.04

.PHONY: help bootstrap check apply lint test

help: ## Lista os comandos
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F':.*## ' '{printf "  make %-10s %s\n", $$1, $$2}'

bootstrap: ## Instala o mínimo para rodar o playbook (ansible, git, make)
	sudo apt-get update && sudo apt-get install -y ansible git make

local.yml:
	@echo "Falta o local.yml. Crie a partir do exemplo: cp local.example.yml local.yml" && exit 1

check: local.yml ## Mostra o que mudaria, sem aplicar (TAGS=... para limitar)
	$(PLAYBOOK) --check --diff -K $(if $(TAGS),--tags $(TAGS))

apply: local.yml ## Aplica na máquina (TAGS=... para limitar)
	$(PLAYBOOK) --diff -K $(if $(TAGS),--tags $(TAGS))

lint: ## Sintaxe e ansible-lint
	$(PLAYBOOK) --syntax-check -e workstation_local_vars=local.example.yml
	ansible-lint

test: ## Roda o playbook num container Ubuntu descartável (sem snaps, serviços e disco)
	docker run --rm -v "$(CURDIR)":/repo:ro -w /repo $(TEST_IMAGE) bash -c '\
		set -e; \
		apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -y -qq ansible >/dev/null; \
		ANSIBLE_CONFIG=/repo/ansible.cfg ansible-playbook site.yml \
			-e workstation_local_vars=local.example.yml -e workstation_user=ubuntu \
			--skip-tags snaps,services,home_disk; \
		echo "== segunda execução (idempotência)"; \
		ANSIBLE_CONFIG=/repo/ansible.cfg ansible-playbook site.yml \
			-e workstation_local_vars=local.example.yml -e workstation_user=ubuntu \
			--skip-tags snaps,services,home_disk | tee /tmp/run2.log; \
		grep -q "changed=0" /tmp/run2.log'
