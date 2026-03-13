# ArgoCD + Azure DevOps + OpenShift POC

A minimal proof-of-concept that connects ArgoCD (running in OpenShift) to an Azure DevOps Git repo using GitOps. Push a manifest change to ADO, ArgoCD syncs it to the cluster automatically.

## What gets deployed

A single-replica nginx container serving a static "Hello ArgoCD" page over TLS. Uses `nginxinc/nginx-unprivileged:alpine` — runs as non-root, listens on 8080, ~20MB image. No custom builds or registries required.

## Repo structure

```
argocd-poc/
├── manifests/                 # OpenShift manifests (this is what ArgoCD watches)
│   ├── configmap.yaml         #   HTML page served by nginx
│   ├── deployment.yaml        #   nginx-unprivileged pod
│   ├── service.yaml           #   ClusterIP service on port 8080
│   └── route.yaml             #   OpenShift Route with TLS edge termination
├── argocd-config/             # ArgoCD setup (apply once to the cluster)
│   ├── repo-secret.yaml       #   Credentials for ArgoCD to pull from ADO
│   └── application.yaml       #   ArgoCD Application CRD
└── scripts/                   # Manual deploy/teardown helpers
    ├── deploy.sh              #   Deploy manifests directly with oc (no ArgoCD)
    └── teardown.sh            #   Delete the project and all resources
```

## Prerequisites

- `oc` CLI authenticated to the OpenShift cluster
- ArgoCD installed (e.g. via the OpenShift GitOps Operator)
- An Azure DevOps repo to push the manifests to
- An ADO Personal Access Token with **Code (Read)** scope

## Quick start

### Option A: Manual deploy first (recommended for sanity check)

Deploy the manifests directly with `oc` to verify they work before involving ArgoCD.

```bash
./scripts/deploy.sh
```

The script creates a `hello-argocd` namespace, applies the manifests, waits for the pod to come up, and prints the route URL with a health check.

When done, tear it down:

```bash
./scripts/teardown.sh
```

### Option B: Full ArgoCD GitOps flow

#### 1. Push manifests to your ADO repo

Copy the `manifests/` directory to the root of your ADO repo and push to `main`:

```bash
git clone https://dev.azure.com/{ORG}/{PROJECT}/_git/{REPO}
cd {REPO}
cp -r /path/to/argocd-poc/manifests .
git add manifests/ && git commit -m "add hello-argocd manifests" && git push
```

#### 2. Generate an ADO Personal Access Token

1. Go to `https://dev.azure.com/{ORG}/_usersSettings/tokens`
2. Create a new token — scope: **Code (Read)**
3. Copy the token

#### 3. Register the repo with ArgoCD

Edit `argocd-config/repo-secret.yaml` and replace:

| Placeholder | Value |
|---|---|
| `{ORG}` | Your ADO organization |
| `{PROJECT}` | Your ADO project |
| `{REPO}` | Your ADO repo name |
| `{YOUR_ADO_PAT}` | The PAT from step 2 |

```bash
oc apply -f argocd-config/repo-secret.yaml
```

Verify in the ArgoCD console: **Settings > Repositories** — your ADO URL should show a green connection status.

#### 4. Create the ArgoCD Application

Edit `argocd-config/application.yaml` with the same `{ORG}`, `{PROJECT}`, `{REPO}` values.

```bash
oc apply -f argocd-config/application.yaml
```

ArgoCD will immediately sync. Watch it in the console or via CLI:

```bash
oc get pods -n hello-argocd -w
```

#### 5. Test the GitOps loop

Make a change in your ADO repo and push:

```bash
# Example: scale to 2 replicas
sed -i 's/replicas: 1/replicas: 2/' manifests/deployment.yaml
git add . && git commit -m "scale to 2 replicas" && git push
```

ArgoCD will detect the change within its polling interval (~3 min) and reconcile. Hit **Refresh** in the ArgoCD console to trigger an immediate sync.

## Configuration notes

- **ArgoCD namespace**: Defaults to `openshift-gitops` (standard for the OpenShift GitOps Operator). If yours differs, update `metadata.namespace` in both files under `argocd-config/`.
- **Sync policy**: Auto-sync is enabled with `selfHeal` (reverts manual cluster edits) and `prune` (removes resources deleted from git).
- **Namespace creation**: The Application is configured with `CreateNamespace=true`, so the `hello-argocd` namespace is created automatically.

## Troubleshooting

| Symptom | Likely cause |
|---|---|
| Repo shows "connection failed" in ArgoCD | PAT is wrong, expired, or missing Code Read scope |
| Application stuck in "Unknown" | `repoURL` or `path` doesn't match — verify the URL and that `manifests/` exists at the repo root |
| ImagePullBackOff | Cluster can't reach `docker.io` — check network policies or pull-through cache |
| Route returns 503 | Pod isn't ready yet — wait a few seconds and retry |
