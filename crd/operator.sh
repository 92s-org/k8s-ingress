#!/bin/bash

while true; do
  kubectl get students -o json | jq -c '.items[]' | while read -r student; do
    # 1. Read the desired state
    NAME=$(jq -r '.metadata.name' <<< "$student")
    STUDENT_UID=$(jq -r '.metadata.uid' <<< "$student")
    BATCH=$(jq -r '.spec.batch' <<< "$student")
    NS="student-$NAME"

    # 2. Create namespace, quota and RBAC
    kubectl apply -f - <<EOF || continue
apiVersion: v1
kind: Namespace
metadata:
  name: $NS
  labels:
    batch: "$BATCH"
  ownerReferences:            # delete student = delete namespace
    - apiVersion: joindevops.com/v1
      kind: Student
      name: $NAME
      uid: $STUDENT_UID
---
apiVersion: v1
kind: ResourceQuota
metadata:
  name: student-quota
  namespace: $NS
spec:
  hard:
    pods: "5"
    services.loadbalancers: "0"
---
apiVersion: rbac.authorization.k8s.io/v1
kind: RoleBinding
metadata:
  name: student-admin
  namespace: $NS
roleRef:
  apiGroup: rbac.authorization.k8s.io
  kind: ClusterRole
  name: admin
subjects:
  - apiGroup: rbac.authorization.k8s.io
    kind: User
    name: $NAME
EOF

    # 3. Report back in status
    kubectl patch student "$NAME" --subresource=status --type=merge \
      -p "{\"status\":{\"namespace\":\"$NS\"}}"
  done
  sleep 10
done