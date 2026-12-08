apiVersion: v1
kind: Secret
metadata:
  name: db-secret
  namespace: jobstream
type: Opaque
stringData:
  POSTGRES_DB: {{ required "database.name est requis" .Values.database.name | quote }}
  POSTGRES_USER: {{ required "database.username est requis" .Values.database.username | quote }}
  POSTGRES_PASSWORD: {{ required "database.password est requis" .Values.database.password | quote }}
