# Inventory Service Kubernetes Templates

These templates define the expected Kubernetes integration contract for the Java 21 / Spring Boot 3+ Inventory Service running on K3s behind `ingress-nginx` (NodePort `30080`).

## Required Replacements by the Application Team

1. **`IMAGE_PLACEHOLDER`** in `deployment.yaml`: Replace with your ECR repository URI and immutable image tag (e.g., `<account>.dkr.ecr.<region>.amazonaws.com/apex-inventory-service:v1.0.0`).
2. **`inventory-db-credentials` Secret**: Create this Kubernetes Secret in namespace `apex-inventory` using values from AWS Secrets Manager (`terraform output inventory_db_secret_arn`)—never use the RDS master secret.
3. **Health & Metrics Endpoints**:
   - Readiness/Liveness probes assume Spring Boot Actuator (`management.endpoint.health.probes.enabled=true`) exposing `/actuator/health/readiness` and `/actuator/health/liveness` on port `8080`.
   - Prometheus `ServiceMonitor` (deployed by `ansible/playbooks/04-monitoring-stack.yml`) scrapes `/actuator/prometheus` on Service port `http` for label `app: inventory-service`.
4. **Routing**: `ingress.yaml` routes `/api/v1` via `ingress-nginx` to `inventory-service:8080`. Note that the ALB target group health check targets `ingress-nginx` natively at `/healthz` on NodePort `30080`.
