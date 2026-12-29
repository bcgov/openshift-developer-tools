#!/bin/bash
OCTOOLSBIN=$(dirname $0)

# =================================================================================================================
# Validation:
# -----------------------------------------------------------------------------------------------------------------
_component_name=${1}
if [ -z "${_component_name}" ]; then
  echo -e \\n"Missing parameter"\\n
  exit 1
fi

# -----------------------------------------------------------------------------------------------------------------
# Initialization:
# -----------------------------------------------------------------------------------------------------------------
if [ -f ${OCTOOLSBIN}/ocFunctions.inc ]; then
  . ${OCTOOLSBIN}/ocFunctions.inc
fi

# Turn on debugging if asked
if [ ! -z "${DEBUG}" ]; then
  set -x
fi

# -----------------------------------------------------------------------------------------------------------------
# Functions:
# -----------------------------------------------------------------------------------------------------------------
generateBuildConfigs() {
  # Suppress the error message from getBuildTemplates when no search path is returned by getTemplateDir
  BUILDS=$(getBuildTemplates $(getTemplateDir ${_component_name}) 2>/dev/null || "")

  # echo "Build templates:"
  # for build in ${BUILDS}; do
  #   echo ${build}
  # done
  # exit 1

  for build in ${BUILDS}; do
    echo -e \\n"Processing build configuration; ${build}..."

    _template="${build}"
    _template_basename=$(getFilenameWithoutExt ${build})
    _buildConfig="${_template_basename}${BUILD_CONFIG_SUFFIX}"
    _searchPath=$(echo $(getDirectory "${_template}") | sed 's~\(^.*/openshift\).*~\1~')

    loadTemplateParameterFiles "${_searchPath}" "${_template_basename}"
    oc -n ${TOOLS} process --local --filename=${_template} "${paramFileArgs[@]}" > ${_buildConfig}
    exitOnError
  done
}
# =================================================================================================================

# =================================================================================================================
# Main Script:
# -----------------------------------------------------------------------------------------------------------------
generateBuildConfigs

if [ -z ${GEN_ONLY} ]; then
  echo -e \\n"Deploying build configuration files ..."
  deployBuildConfigs
fi
# =================================================================================================================
