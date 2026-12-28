# The Argo CD Application: "keep the cluster matching helm/hello-world on the gitops branch".
# Applied once (see the runbook). GITHUB-USER/REPO-NAME and __ECR_REPOSITORY__ are filled in at
# apply time, so no account ID or username lands in Git. The image TAG does live in Git
# (helm/hello-world/values.yaml), and GitHub Actions updates it, which is what makes this GitOps.
apiVersion: argoproj.io/v1alpha1
kind: Application
metadata:
  name: hello-world
  namespace: argocd
  # Deleting the Application also deletes everything it deployed, so teardown leaves no load
  # balancer behind to block "terraform destroy".
  finalizers:
    - resources-finalizer.argocd.argoproj.io
spec:
  project: default
  source:
    # SSH address: Argo CD reads the repository with a read-only deploy key.
    repoURL: git@github.com:GITHUB-USER/REPO-NAME.git
    targetRevision: gitops
    path: helm/hello-world
    helm:
      releaseName: hello-world
      parameters:
        - name: image.repository
          value: __ECR_REPOSITORY__
  destination:
    server: https://kubernetes.default.svc
    namespace: hello-world
  syncPolicy:
    automated:
      prune: true     # delete objects that were removed from Git
      selfHeal: true  # undo changes made by hand in the cluster
    syncOptions:
      - CreateNamespace=true