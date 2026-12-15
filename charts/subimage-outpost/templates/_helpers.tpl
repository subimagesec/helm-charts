{{/*
Expand the name of the chart.
*/}}
{{- define "subimage-outpost.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "subimage-outpost.fullname" -}}
{{- if .Values.fullnameOverride }}
{{- .Values.fullnameOverride | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- $name := default .Chart.Name .Values.nameOverride }}
{{- if contains $name .Release.Name }}
{{- .Release.Name | trunc 63 | trimSuffix "-" }}
{{- else }}
{{- printf "%s-%s" .Release.Name $name | trunc 63 | trimSuffix "-" }}
{{- end }}
{{- end }}
{{- end }}

{{/*
Create chart name and version as used by the chart label.
*/}}
{{- define "subimage-outpost.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels
*/}}
{{- define "subimage-outpost.labels" -}}
helm.sh/chart: {{ include "subimage-outpost.chart" . }}
{{ include "subimage-outpost.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels
*/}}
{{- define "subimage-outpost.selectorLabels" -}}
app.kubernetes.io/name: {{ include "subimage-outpost.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Client ID of the workload identity, or empty when the outpost uses the
registration key. A release upgraded with --reuse-values from a chart older
than 1.9.0 has no outpost.workloadIdentity, which reads as empty.
*/}}
{{- define "subimage-outpost.workloadIdentityClientId" -}}
{{- (.Values.outpost.workloadIdentity | default dict).clientId | default "" -}}
{{- end }}

{{/*
Path the outpost reads its workload identity token from.
*/}}
{{- define "subimage-outpost.idTokenPath" -}}
{{- (.Values.outpost.workloadIdentity | default dict).idTokenPath | default "/var/run/secrets/tailscale/token" -}}
{{- end }}

{{/*
Whether the chart mounts a projected service account token for the outpost.
*/}}
{{- define "subimage-outpost.projectsToken" -}}
{{- if and (include "subimage-outpost.workloadIdentityClientId" .) (not (.Values.outpost.workloadIdentity | default dict).idTokenPath) -}}
true
{{- end -}}
{{- end }}

{{/*
Return the secret name for the auth key.
If authKey.secret.create is true, use the chart-generated name.
If false, use the user-provided authKey.secret.name.
*/}}
{{- define "subimage-outpost.authKeySecretName" -}}
{{- if .Values.outpost.authKey.secret.create -}}
{{- printf "%s-secrets" (include "subimage-outpost.fullname" .) -}}
{{- else -}}
{{- required "outpost.authKey.secret.name is required when outpost.authKey.secret.create is false" .Values.outpost.authKey.secret.name -}}
{{- end -}}
{{- end }}

{{/*
Validate and return rbac.configMaps.
*/}}
{{- define "subimage-outpost.configMapScope" -}}
{{- /* Only an absent key falls back to "all": helm upgrade --reuse-values from a chart older than 1.6.0 has no rbac.configMaps. */ -}}
{{- $scope := "all" -}}
{{- if hasKey .Values.rbac "configMaps" -}}
{{- $scope = .Values.rbac.configMaps -}}
{{- end -}}
{{- if not (has $scope (list "all" "awsAuth" "none")) -}}
{{- fail (printf "rbac.configMaps must be one of all, awsAuth, none (got %v)" (toJson $scope)) -}}
{{- end -}}
{{- $scope -}}
{{- end }}

{{/*
Pod template labels: selector labels plus podLabels. Selector labels are
immutable on a Deployment, so overriding one would orphan the running pod.
*/}}
{{- define "subimage-outpost.podLabels" -}}
{{- $selector := include "subimage-outpost.selectorLabels" . | fromYaml -}}
{{- range $key, $value := .Values.podLabels -}}
{{- if hasKey $selector $key -}}
{{- fail (printf "podLabels cannot set the selector label %s" $key) -}}
{{- end -}}
{{- end -}}
{{- include "subimage-outpost.selectorLabels" . }}
{{- range $key, $value := .Values.podLabels }}
{{ $key }}: {{ $value | toString | quote }}
{{- end }}
{{- end }}

{{/*
The TCP port a proxy URL connects to: its own port, else its scheme's default.
A URL without a scheme is read as http://, as Go's proxy handling reads it.
*/}}
{{- define "subimage-outpost.proxyPort" -}}
{{- $url := urlParse (ternary . (printf "http://%s" .) (contains "://" .)) -}}
{{- $port := trimPrefix ":" (regexFind ":[0-9]+$" $url.host) -}}
{{- if $port -}}
{{- $port -}}
{{- else if eq $url.scheme "https" -}}
443
{{- else if hasPrefix "socks" $url.scheme -}}
1080
{{- else -}}
80
{{- end -}}
{{- end }}
