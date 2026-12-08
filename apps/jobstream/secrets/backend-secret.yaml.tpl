apiVersion: v1
kind: Secret
metadata:
  name: backend-secret
  namespace: jobstream
type: Opaque
stringData:
  SPRING_DATASOURCE_USERNAME: {{ required "database.username est requis" .Values.database.username | quote }}
  SPRING_DATASOURCE_PASSWORD: {{ required "database.password est requis" .Values.database.password | quote }}
  JWT_SECRET: {{ required "backend.jwtSecret est requis" .Values.backend.jwtSecret | quote }}
  ADZUNA_APP_ID: {{ required "backend.adzunaAppId est requis" .Values.backend.adzunaAppId | quote }}
  ADZUNA_APP_KEY: {{ required "backend.adzunaAppKey est requis" .Values.backend.adzunaAppKey | quote }}
