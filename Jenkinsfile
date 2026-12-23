// Deploy pipeline for main. On every push: build the image, push it to ECR tagged
// <build number>-<short commit>, deploy it to EKS with Helm, check every pod runs the new image,
// then smoke-test the public address. AWS access comes from the server's instance role, so no
// keys are stored here or in Jenkins.
pipeline {
  agent any

  options {
    timestamps()
    disableConcurrentBuilds()          // two deploys at once would race each other
    timeout(time: 30, unit: 'MINUTES')
    skipDefaultCheckout()              // one checkout, in its own stage below
  }

  triggers {
    githubPush()                        // GitHub webhook -> /github-webhook/ starts a build
  }

  environment {
    AWS_REGION = 'us-east-2'
    CLUSTER    = 'demo-eks'             // must match project_name in terraform/variables.tf
    REPO_NAME  = 'demo-hello-world'
    NAMESPACE  = 'hello-world'
    RELEASE    = 'hello-world'
    KUBECONFIG = "${env.WORKSPACE}/.kube/config"  // per-build kubeconfig, deleted afterwards
  }

  stages {
    stage('Checkout') {
      steps {
        checkout scm
      }
    }

    stage('Resolve tag and targets') {
      steps {
        script {
          // Build number + short commit: unique for every run, and traceable to the code.
          def commit = sh(script: 'git rev-parse --short=7 HEAD', returnStdout: true).trim()
          env.IMAGE_TAG  = "${env.BUILD_NUMBER}-${commit}"
          // The account ID is looked up at run time, never written into the repo.
          env.ACCOUNT_ID = sh(script: 'aws sts get-caller-identity --query Account --output text', returnStdout: true).trim()
          env.REGISTRY   = "${env.ACCOUNT_ID}.dkr.ecr.${env.AWS_REGION}.amazonaws.com"
          env.IMAGE      = "${env.REGISTRY}/${env.REPO_NAME}"
          echo "Image tag: ${env.IMAGE_TAG}"
        }
      }
    }

    stage('Build image') {
      steps {
        // --provenance=false: push one plain image, not an index plus attestation entries.
        sh 'docker build --provenance=false -t "$IMAGE:$IMAGE_TAG" ./app'
      }
    }

    stage('Push to ECR') {
      steps {
        sh '''
          aws ecr get-login-password --region "$AWS_REGION" | docker login --username AWS --password-stdin "$REGISTRY"
          docker push "$IMAGE:$IMAGE_TAG"
        '''
      }
    }

    stage('Deploy with Helm') {
      steps {
        // --rollback-on-failure (Helm 4's name for --atomic): if the new pods never become ready,
        // Helm puts the previous release back, so a bad build can't leave the site down.
        sh '''
          mkdir -p "$(dirname "$KUBECONFIG")"
          aws eks update-kubeconfig --region "$AWS_REGION" --name "$CLUSTER" --kubeconfig "$KUBECONFIG"
          helm upgrade --install "$RELEASE" ./helm/hello-world --namespace "$NAMESPACE" \
            --set image.repository="$IMAGE" --set image.tag="$IMAGE_TAG" \
            --rollback-on-failure --timeout 5m
        '''
      }
    }

    stage('Verify rollout') {
      steps {
        // rollout status succeeds only when every pod of the new version is available. Then confirm
        // the Deployment really carries this build's image (Helm may have rolled back to an older one).
        sh '''
          kubectl rollout status deployment/"$RELEASE" --namespace "$NAMESPACE" --timeout=3m
          deployed=$(kubectl get deployment "$RELEASE" --namespace "$NAMESPACE" -o jsonpath='{.spec.template.spec.containers[0].image}')
          echo "Deployment image tag: ${deployed##*:}"
          kubectl get pods --namespace "$NAMESPACE" -l app.kubernetes.io/instance="$RELEASE" -o wide
          if [ "$deployed" != "$IMAGE:$IMAGE_TAG" ]; then
            echo "FAILED: expected tag $IMAGE_TAG"
            exit 1
          fi
        '''
      }
    }

    stage('Smoke test') {
      steps {
        // Up to 5 minutes: a brand-new load balancer needs time to get an address and pass health checks.
        sh '''
          ok=false
          for attempt in $(seq 1 30); do
            host=$(kubectl get ingress "$RELEASE" --namespace "$NAMESPACE" -o jsonpath='{.status.loadBalancer.ingress[0].hostname}')
            if [ -n "$host" ] &&
               curl -fsS --max-time 10 "http://$host/" | grep -q "Hello, World!" &&
               curl -fsS --max-time 10 "http://$host/healthz" | grep -q '"ok"'; then
              ok=true
              break
            fi
            echo "Attempt $attempt: not ready, retrying in 10s"
            sleep 10
          done
          if [ "$ok" != true ]; then
            echo "FAILED: the app never answered correctly through the load balancer"
            exit 1
          fi
          echo "App URL: http://$host"
          # /metrics lives on its own port, which the load balancer never forwards to.
          metrics_code=$(curl -s -o /dev/null -w '%{http_code}' --max-time 10 "http://$host/metrics" || true)
          if [ "$metrics_code" != "404" ]; then
            echo "FAILED: /metrics answered $metrics_code through the load balancer; it must stay internal"
            exit 1
          fi
          echo "OK: http://$host answers, and /metrics is not public"
        '''
      }
    }
  }

  post {
    always {
      // Keep the disk from filling, and leave no credentials behind on the server.
      sh '''
        docker rmi "$IMAGE:$IMAGE_TAG" || true
        docker image prune -f --filter "until=24h"
        docker logout "$REGISTRY" || true
        rm -f "$KUBECONFIG"
      '''
    }
    success {
      echo "Deployed ${env.IMAGE_TAG}"
    }
  }
}
