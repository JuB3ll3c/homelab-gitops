# Regenerating JobStream SealedSecrets

The `.yaml.tpl` files in this directory preserve the Helm templates for Secrets
without their values. They remain outside the deployed chart: Argo CD should
only apply the `SealedSecret` manifests in `infra/helm/jobstream/templates/`.

## Prerequisites

- Helm and `kubeseal` installed on the machine used for generation.
- The public certificate of the target cluster's Sealed Secrets controller.
- The original secret values stored in a password manager.

Encryption with the certificate does not require cluster access.
The public certificate can be shared; the controller's private keys must be
backed up in secure storage outside Git.

## Prepare local values

From the repository root, create `infra/helm/jobstream/values-secret.yaml`
with the actual values. This path is already ignored by Git. Use the following
structure and replace all example values:

```yaml
database:
  name: 'database-name'
  username: 'database-user'
  password: 'database-password'
backend:
  jwtSecret: 'jwt-secret'
  adzunaAppId: 'adzuna-app-id'
  adzunaAppKey: 'adzuna-app-key'
```

To reuse an existing local file containing these fields, adjust `secret_values`
in the command below. Never commit this file.
The database name must match the name used in the public configuration to build
the backend's JDBC URL.

## Generate both encrypted manifests

Run this Bash block from the repository root. Adjust `cert` to the location of
the public certificate. The temporary chart contains only the templates;
rendered plaintext Secrets pass directly from Helm to `kubeseal`.

```bash
bash <<'BASH'
set -euo pipefail
umask 077

cert="$HOME/sealed-secrets.pem"
secret_values="infra/helm/jobstream/values-secret.yaml"
output_dir="infra/helm/jobstream/templates"

test -r "$cert"
test -r "$secret_values"
test -d "$output_dir"

work_dir="$(mktemp -d)"
trap 'rm -rf "$work_dir"' EXIT
mkdir -p "$work_dir/chart/templates"
cat > "$work_dir/chart/Chart.yaml" <<'YAML'
apiVersion: v2
name: jobstream-secret-generation
version: 0.1.0
YAML

for component in backend db; do
  cp "infra/secrets/${component}-secret.yaml.tpl" \
    "$work_dir/chart/templates/${component}-secret.yaml"
done

for component in backend db; do
  helm template jobstream "$work_dir/chart" \
    -f "$secret_values" \
    --show-only "templates/${component}-secret.yaml" \
    | kubeseal --cert "$cert" --scope strict --format yaml \
      > "$work_dir/${component}-sealed-secret.yaml"
done

# Replace the outputs only after both generation steps succeed.
# Keep the existing filenames, even though their content is a SealedSecret.
for component in backend db; do
  cp "$work_dir/${component}-sealed-secret.yaml" \
    "$output_dir/${component}-secret.yaml"
done
BASH
```

The templates reject missing or empty values. The outputs replace the chart's
existing `backend-secret.yaml` and `db-secret.yaml` files.
Do not add another manifest that manages the same Secret alongside them.

## Verify and deploy

Check that each output contains `kind: SealedSecret`, `spec.encryptedData`,
and the expected name and namespace:

| Secret | Namespace | Encrypted keys |
| --- | --- | --- |
| `backend-secret` | `jobstream` | `SPRING_DATASOURCE_USERNAME`, `SPRING_DATASOURCE_PASSWORD`, `JWT_SECRET`, `ADZUNA_APP_ID`, `ADZUNA_APP_KEY` |
| `db-secret` | `jobstream` | `POSTGRES_DB`, `POSTGRES_USER`, `POSTGRES_PASSWORD` |

Review the diff before committing only the templates, documentation, and
encrypted manifests. Argo CD applies the SealedSecrets; the controller creates
the Kubernetes Secrets consumed by the Deployments.

## Update a secret or rebuild the cluster

- Update the original values in your password manager, then update the local file.
- Run generation again with the target cluster's certificate and commit the outputs.
- Sync Argo CD, verify that the Secrets were created, then restart the affected
  Deployments to refresh their environment variables.
- Changing the local values file alone does not update existing encrypted manifests.
- The `strict` scope binds encryption to the Secret's name and namespace.
  Changing either requires encrypting the values again.
- To rebuild the cluster, restore the controller's private keys or encrypt the
  original values again with the new controller's certificate.
- On an already initialized PostgreSQL volume, changing `POSTGRES_PASSWORD` in
  the Secret does not change the database password: coordinate this rotation
  with an update to the PostgreSQL role.

Reference: [official Sealed Secrets documentation](https://github.com/bitnami/sealed-secrets).
