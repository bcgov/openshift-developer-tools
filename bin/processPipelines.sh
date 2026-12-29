#!/bin/bash

OCTOOLSBIN=$(dirname $0)

if [ -z "${SETTINGS_LOADED}" ] && [ -f ${OCTOOLSBIN}/settings.sh ]; then
  . ${OCTOOLSBIN}/settings.sh
fi

if [ -f ${OCTOOLSBIN}/ocFunctions.inc ]; then
  . ${OCTOOLSBIN}/ocFunctions.inc
fi

# Turn on debugging if asked
if [ ! -z "${DEBUG}" ]; then
  set -x
fi
# =================================================================================================================

# Get list of all of the Jenkinsfiles in the project ...
JENKINS_FILES=$(getJenkinsFiles)

# echo "Jenkins files:"
# for _jenkinsFile in ${JENKINS_FILES}; do
#   echo ${_jenkinsFile}
# done
# exit 1

# Process the pipeline for each one ...
for _jenkinsFile in ${JENKINS_FILES}; do
  echo -e \\n"Processing Jenkins Pipeline; ${_jenkinsFile}  ..."

  _template="${PIPELINE_JSON}"
  _output="${_jenkinsFile}-pipeline${BUILD_CONFIG_SUFFIX}"

  initParameterFiles
  for _profile in "${paramProfiles[@]}"; do
    addParameterFile "$(PROFILE="${_profile}" getPipelineParameterFileOutputPath "${_jenkinsFile}")"
    if [ -n "${APPLY_LOCAL_SETTINGS}" ]; then
      _localParams=$(PROFILE="${_profile}" getPipelineParameterFileOutputPath "${_jenkinsFile}" openshift)
      # genPipelineParams.sh writes local files in the current openshift directory.
      if [ ! -f "${_localParams}" ]; then
        _localParams=$(PROFILE="${_profile}" getPipelineParameterFileOutputPath "${_jenkinsFile}" .)
      fi
      addParameterFile "${_localParams}"
    fi
  done

  oc -n ${TOOLS} process --local --filename=${_template} "${paramFileArgs[@]}" > ${_output}
  exitOnError
done

if [ -z ${GEN_ONLY} ]; then
  echo -e \\n"Deploying pipeline configuration files ..."
  deployBuildConfigs
fi

# Delete the configuration files if the keep command line option was not specified.
if [ -z "${KEEPJSON}" ]; then
  echo -e \\n"Removing temporary pipeline configuration files ..."
  cleanBuildConfigs
fi
