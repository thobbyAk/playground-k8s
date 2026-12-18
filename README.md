# playground-k8s

The goal is a Redis setup with one primary and two replicas, plus three Sentinels that promote a replica when the primary dies.

## What is here

- `kind/cluster.yaml`: a local Kubernetes cluster with 1 control-plane node and 2 workers
- `redis/`: the Helm chart for Redis and Sentinel
- `scripts/failover-drill.sh`: deletes the primary and prints what clients see while Sentinel promotes a replica

## Requirements

- Docker Desktop, running
- `kind`, `kubectl`, `helm` (install with `brew install kind kubectl helm`)

## Setup

Create the cluster:

```bash
kind create cluster --config kind/cluster.yaml --name playground
kubectl get nodes
```

You should see three nodes, all `Ready`.

Create the namespace and the password. The chart reads the password from a Secret, so it never goes into git. Pick your own password, with letters and numbers only:

```bash
kubectl create namespace redis
kubectl -n redis create secret generic redis-auth --from-literal=password='YOUR-PASSWORD'
```

Install the chart:

```bash
helm lint redis/
helm install redis redis/ -n redis
kubectl -n redis get pods -w
```

Wait until there are six pods running: `redis-0`, `redis-1`, `redis-2`, and `redis-sentinel-0`, `redis-sentinel-1`, `redis-sentinel-2`.

## Check it works

Ask Sentinel who the primary is:

```bash
kubectl -n redis exec redis-sentinel-0 -- redis-cli -p 26379 SENTINEL get-master-addr-by-name mymaster
```

Run the failover drill. It deletes the current primary and prints what happens to writes for about a minute:

```bash
./scripts/failover-drill.sh
```

## Useful commands

Show the role of a Redis pod (`master` or `slave`):

```bash
kubectl -n redis exec redis-0 -- redis-cli INFO replication | grep role
```

Remove everything:

```bash
helm uninstall redis -n redis
kubectl -n redis delete pvc --all
kubectl delete namespace redis
kind delete cluster --name playground
```

Helm uninstall does not delete the disks (PVCs), so the `delete pvc` line is needed to remove the data.

## Notes

- Pods are named by number, so `redis-0` is always the first pod. Sentinel decides which pod is the primary, not the number.
- Sentinel and Redis both use DNS names such as `redis-0.redis-headless`. Pod IP addresses change when a pod restarts, so don't hard-code them.

