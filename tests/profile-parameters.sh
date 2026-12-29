#!/bin/bash
# Run with bash tests/profile-parameters.sh. No OpenShift cluster is needed.
set -eo pipefail

bin=$(cd "$(dirname "$0")/../bin" && pwd)
project=$(mktemp -d)
trap 'rm -rf "$project"' EXIT
mkdir -p "$project/openshift/templates" "$project/api"
cd "$project/openshift"

# Record the actual file order passed to oc process. The first file defining
# a key wins. Provide a valid result for the update path's jq filter.
oc() {
  local arg
  for arg in "$@"; do
    case "$arg" in
      --param-file=*) basename "${arg#--param-file=}" >> calls ;;
      --param=*) echo "$arg" >> calls ;;
    esac
  done
  echo '{"items":[{"kind":"Secret"},{"kind":"Deployment"}]}'
}
export -f oc

# Run the generated override fixture through Bash without an executable bit.
env() {
  command env "${@:1:$#-1}" bash "${!#}"
}
export -f env

check() {
  local expected=$1
  shift
  : > calls
  bash "$@" > /dev/null
  diff -u <(printf '%s\n' "$expected") calls
}

export PROJECT_DIR=.. TEMPLATE_DIR=templates PROJECT_NAMESPACE=demo TOOLS=demo-tools
export _defaultProfileName=default _componentSettingsFileName=component.settings.sh
export DEPLOYMENT_ENV_NAME=dev OPERATION=create OVERRIDE_PARAM_SUFFIX=overrides.param
export BUILD_CONFIG_SUFFIX=_Build.json DEPLOYMENT_CONFIG_SUFFIX=_Deploy.json
export PIPELINE_JSON=pipeline.json PIPELINEPARAM=pipeline.param
export GEN_ONLY=1 KEEPJSON=1 SETTINGS_LOADED=1 PROFILE=blue
unset APPLY_LOCAL_SETTINGS IGNORE_PROFILES COMP include_templates ignore_templates

echo 'kind: BuildConfig' > templates/api-build.yaml
echo 'kind: Deployment' > templates/api-deploy.yaml
touch ../api/Jenkinsfile
echo 'SHARED=base' > templates/api-build.param
echo 'SHARED=base' > ../api/Jenkinsfile.pipeline.param
check 'api-build.param' "$bin/compBuilds.sh" .
check 'Jenkinsfile.pipeline.param' "$bin/processPipelines.sh"

touch templates/api-build.{blue,local,blue.local}.param
touch ../api/Jenkinsfile.blue.pipeline.param
touch api.Jenkinsfile.{local,blue.local}.pipeline.param
check $'api-build.blue.param\napi-build.param' "$bin/compBuilds.sh" .
check $'Jenkinsfile.blue.pipeline.param\nJenkinsfile.pipeline.param' "$bin/processPipelines.sh"
APPLY_LOCAL_SETTINGS=1 check $'api-build.blue.local.param\napi-build.blue.param\napi-build.local.param\napi-build.param' "$bin/compBuilds.sh" .
APPLY_LOCAL_SETTINGS=1 check $'api.Jenkinsfile.blue.local.pipeline.param\nJenkinsfile.blue.pipeline.param\napi.Jenkinsfile.local.pipeline.param\nJenkinsfile.pipeline.param' "$bin/processPipelines.sh"
PROFILE=default check 'api-build.param' "$bin/compBuilds.sh" .
IGNORE_PROFILES=1 check 'api-build.param' "$bin/compBuilds.sh" .
PROFILE= check 'Jenkinsfile.pipeline.param' "$bin/processPipelines.sh"

printf 'SHARED=base\nVALUE=base\n' > templates/api-deploy.param
echo 'VALUE=dev' > templates/api-deploy.dev.param
echo 'VALUE=local' > templates/api-deploy.local.param
echo 'VALUE=blue' > templates/api-deploy.blue.param
echo 'VALUE=blue-dev' > templates/api-deploy.blue.dev.param
echo 'VALUE=blue-local' > templates/api-deploy.blue.local.param
cat > api-deploy.overrides.sh <<'EOF'
echo "--param=CHECK=$SHARED-$VALUE"
EOF

check $'--param=CHECK=base-blue-dev\napi-deploy.blue.dev.param\napi-deploy.blue.param\napi-deploy.dev.param\napi-deploy.param' "$bin/compDeployments.sh" .
APPLY_LOCAL_SETTINGS=1 OPERATION=update check $'--param=CHECK=base-blue-local\napi-deploy.blue.local.param\napi-deploy.blue.dev.param\napi-deploy.blue.param\napi-deploy.local.param\napi-deploy.dev.param\napi-deploy.param' "$bin/compDeployments.sh" .
jq -e '.items == [{"kind":"Deployment"}]' api-deploy_Deploy.json > /dev/null
PROFILE=green check $'--param=CHECK=base-dev\napi-deploy.dev.param\napi-deploy.param' "$bin/compDeployments.sh" .
PROFILE=dev check $'--param=CHECK=base-dev\napi-deploy.dev.param\napi-deploy.param' "$bin/compDeployments.sh" .

echo "Profile parameter tests passed."
