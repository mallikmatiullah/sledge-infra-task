#!/usr/bin/env bash
# Produce a `terraform plan` for infra/envs/dev without an AWS account.
# Same steps as the `terraform` job in .github/workflows/ci.yml.
#
# The official modules read the account ID through sts:GetCallerIdentity, so
# STS is answered by a local moto server (placeholder account 123456789012).
# Every other resource is new, so the plan makes no other AWS call. State is
# local and throwaway: the S3 backend is swapped for a local one through a
# git-ignored override file.
#
# Requires: terraform, and docker (motoserver/moto image) or `moto_server`
# on PATH (pip install "moto[server]").
# Output: docs/terraform-plan.txt
set -euo pipefail

MOTO_VERSION="5.2.7"
repo_root="$(cd "$(dirname "$0")/.." && pwd)"
env_dir="$repo_root/infra/envs/dev"
out="$repo_root/docs/terraform-plan.txt"
port="${MOTO_PORT:-5055}"

export AWS_ACCESS_KEY_ID=placeholder AWS_SECRET_ACCESS_KEY=placeholder
export AWS_REGION="${AWS_REGION:-us-east-1}"
unset AWS_PROFILE AWS_SESSION_TOKEN

override="$env_dir/backend_override.tf"
moto_pid="" moto_container=""
cleanup() {
  [[ -n "$moto_pid" ]] && kill "$moto_pid" 2>/dev/null || true
  [[ -n "$moto_container" ]] && docker rm -f "$moto_container" >/dev/null 2>&1 || true
  rm -f "$override" "$env_dir/offline.tfplan"
}
trap cleanup EXIT

if command -v moto_server >/dev/null; then
  moto_server -H 127.0.0.1 -p "$port" >/dev/null 2>&1 &
  moto_pid=$!
else
  moto_container=$(docker run -d --rm -p "127.0.0.1:$port:5000" "motoserver/moto:$MOTO_VERSION")
fi

moto_ready=""
for _ in $(seq 1 100); do
  curl -sf "http://127.0.0.1:$port/moto-api/" >/dev/null && moto_ready=1 && break
  sleep 0.3
done
[[ -n "$moto_ready" ]] || { echo "moto did not start on port $port" >&2; exit 1; }

printf 'terraform {\n  backend "local" {}\n}\n' >"$override"

cd "$env_dir"
terraform init -input=false -reconfigure >/dev/null
terraform plan -input=false -lock=false \
  -var "sts_endpoint=http://127.0.0.1:$port" -var "aws_account_id=123456789012" \
  -out offline.tfplan >/dev/null
terraform show -no-color offline.tfplan >"$out"

echo "Plan written to ${out#"$repo_root"/}"
grep -E '^Plan:' "$out"
echo "Note: infra/envs/dev now uses a local backend. Before a real plan/apply run:"
echo "  terraform -chdir=infra/envs/dev init -reconfigure -backend-config=backend.hcl"
