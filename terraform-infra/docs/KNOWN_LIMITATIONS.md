# Apex Inventory — Known Limitations

1. **No Workload-Level IAM Isolation Inside Self-Managed K3s**: All K3s worker nodes share one EC2 instance profile (`k3s-role`). With `http_put_response_hop_limit = 1`, Pods cannot query IMDS directly; however, node-level `hostNetwork` processes (such as `fluent-bit`) and Kubernetes Secrets must be managed carefully by cluster administrators.
2. **EBS Volume AZ Affinity**: `ebs-gp3` uses `WaitForFirstConsumer` so EBS volumes are created in the same AZ as the scheduled Prometheus/Grafana pod. If a single AZ fails, an EBS volume in that AZ cannot attach to a worker in another AZ; Prometheus/Grafana are single-replica by default.
3. **Control Plane Sizing**: `t3.medium` (4 GB RAM) is a configurable baseline for the 3-node embedded etcd Control Plane. Production clusters with high Pod/CRD churn should load-test etcd latency and upgrade `control_plane_instance_type` if memory or CPU pressure appears.
4. **Windows Host Validation Limitations**: `bash -n`, Python YAML parsing, and `ansible-playbook --syntax-check` could not be executed locally on this Windows host because WSL `bash`, `python`, and `ansible-playbook` were not installed.
5. **Missing Application Artifacts**: Frontend source, Inventory Spring Boot Docker image, and Notification Lambda ZIP are external to this repository and remain unverified at runtime.
