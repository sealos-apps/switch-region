{{/*
Expand the name of the chart.
*/}}
{{- define "switch-region.name" -}}
{{- default .Chart.Name .Values.nameOverride | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Create a default fully qualified app name.
*/}}
{{- define "switch-region.fullname" -}}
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
{{- define "switch-region.chart" -}}
{{- printf "%s-%s" .Chart.Name .Chart.Version | replace "+" "_" | trunc 63 | trimSuffix "-" }}
{{- end }}

{{/*
Common labels.
*/}}
{{- define "switch-region.labels" -}}
helm.sh/chart: {{ include "switch-region.chart" . }}
{{ include "switch-region.selectorLabels" . }}
{{- if .Chart.AppVersion }}
app.kubernetes.io/version: {{ .Chart.AppVersion | quote }}
{{- end }}
app.kubernetes.io/managed-by: {{ .Release.Service }}
{{- end }}

{{/*
Selector labels.
*/}}
{{- define "switch-region.selectorLabels" -}}
app.kubernetes.io/name: {{ include "switch-region.name" . }}
app.kubernetes.io/instance: {{ .Release.Name }}
{{- end }}

{{/*
Legacy selector labels keep upgrades compatible with the upstream manifest.
*/}}
{{- define "switch-region.legacySelectorLabels" -}}
app: {{ include "switch-region.fullname" . }}
{{- end }}

{{- define "switch-region.ingressHost" -}}
{{- if .Values.ingress.host -}}
{{- .Values.ingress.host -}}
{{- else -}}
{{- $cloudDomain := required "cloudDomain is required when ingress.host is empty" .Values.cloudDomain -}}
{{- printf "%s.%s" (default "cloud" .Values.ingress.hostPrefix) $cloudDomain -}}
{{- end -}}
{{- end }}
