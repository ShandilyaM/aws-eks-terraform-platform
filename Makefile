SHELL := /bin/bash
.DEFAULT_GOAL := help

TF_DIR        ?= terraform
CLUSTER_NAME  ?= $(shell grep -E '^cluster_name' $(TF_DIR)/terraform.tfvars 2>/dev/null | sed -E 's/.*= *"([^"]+)".*/\1/')
REGION        ?= $(shell grep -E '^region'       $(TF_DIR)/terraform.tfvars 2>/dev/null | sed -E 's/.*= *"([^"]+)".*/\1/')

.PHONY: help
help: ## Show this help
	@grep -E '^[a-zA-Z_-]+:.*?## .*$$' $(MAKEFILE_LIST) \
		| awk 'BEGIN {FS = ":.*?## "}; {printf "\033[36m%-22s\033[0m %s\n", $$1, $$2}'

.PHONY: init
init: ## terraform init
	cd $(TF_DIR) && terraform init -upgrade

.PHONY: fmt
fmt: ## terraform fmt (recursive)
	cd $(TF_DIR) && terraform fmt -recursive

.PHONY: validate
validate: ## terraform validate
	cd $(TF_DIR) && terraform validate

.PHONY: lint
lint: fmt ## terraform fmt -check + tflint
	cd $(TF_DIR) && terraform fmt -check -recursive
	@command -v tflint >/dev/null 2>&1 && (cd $(TF_DIR) && tflint --recursive) || echo "tflint not installed, skipping"

.PHONY: plan
plan: ## terraform plan
	cd $(TF_DIR) && terraform plan -out=tfplan

.PHONY: apply
apply: ## terraform apply (uses ./tfplan if present)
	cd $(TF_DIR) && (test -f tfplan && terraform apply tfplan) || (cd $(TF_DIR) && terraform apply)

.PHONY: destroy
destroy: ## terraform destroy
	cd $(TF_DIR) && terraform destroy

.PHONY: kubeconfig
kubeconfig: ## Update local kubeconfig for the EKS cluster
	@if [ -z "$(CLUSTER_NAME)" ] || [ -z "$(REGION)" ]; then \
		echo "ERROR: cluster_name or region not set. Edit $(TF_DIR)/terraform.tfvars."; \
		exit 1; \
	fi
	aws eks update-kubeconfig --region $(REGION) --name $(CLUSTER_NAME)
	kubectl config current-context

.PHONY: install-addons
install-addons: ## Re-apply only the addons module (AWS LBC, autoscaler, metrics-server)
	cd $(TF_DIR) && terraform apply -target=module.addons

.PHONY: install-observability
install-observability: ## Install kube-prometheus-stack into the monitoring namespace
	bash observability/install-observability.sh

.PHONY: deploy-sample
deploy-sample: ## Apply the sample app manifests
	kubectl apply -f k8s/namespace.yaml
	kubectl apply -f k8s/sample-app/

.PHONY: clean
clean: ## Remove local terraform plan files (does not touch state)
	find $(TF_DIR) -name 'tfplan' -delete
	find $(TF_DIR) -name '*.tfplan' -delete
