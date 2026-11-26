pipeline {
    agent any

    options {
        disableConcurrentBuilds()
    }

    parameters {
        string(
            name: 'IMAGE_REPOSITORY',
            defaultValue: 'docker.io/votre-compte/pharmacie-sante-plus',
            description: 'Dépôt Docker Hub complet (ex. docker.io/moncompte/pharmacie-sante-plus)'
        )
    }

    environment {
        IMAGE_TAG = "${BUILD_NUMBER}"
    }

    stages {
        stage('Vérifier le site') {
            steps {
                sh '''
                    test -s pharmacie-v2/index.html
                    test -s pharmacie-v2/style.css
                    test -s pharmacie-v2/images/pharmacie.jpeg
                    grep -q '<title>Pharmacie Santé Plus' pharmacie-v2/index.html
                    grep -q 'healthz' docker/default.conf
                '''
            }
        }

        stage('Construire l’image') {
            steps {
                sh 'docker build --pull -t "$IMAGE_REPOSITORY:$IMAGE_TAG" .'
            }
        }

        stage('Publier l’image') {
            when {
                branch 'main'
            }
            steps {
                withCredentials([usernamePassword(
                    credentialsId: 'dockerhub',
                    usernameVariable: 'DOCKERHUB_USER',
                    passwordVariable: 'DOCKERHUB_TOKEN'
                )]) {
                    sh '''
                        set +x
                        trap 'docker logout docker.io >/dev/null 2>&1 || true' EXIT
                        printf '%s' "$DOCKERHUB_TOKEN" | docker login --username "$DOCKERHUB_USER" --password-stdin docker.io
                        docker push "$IMAGE_REPOSITORY:$IMAGE_TAG"
                    '''
                }
            }
        }

        stage('Déployer sur Kubernetes') {
            when {
                branch 'main'
            }
            steps {
                withCredentials([
                    file(credentialsId: 'kubeconfig', variable: 'KUBECONFIG'),
                    string(credentialsId: 'grafana-admin-password', variable: 'GRAFANA_ADMIN_PASSWORD')
                ]) {
                    sh '''
                        set +x
                        kubectl apply -f k8s/namespace.yaml
                        kubectl create secret generic grafana-auth \
                            --namespace pharmacie \
                            --from-literal=admin-user=admin \
                            --from-literal=admin-password="$GRAFANA_ADMIN_PASSWORD" \
                            --dry-run=client -o yaml | kubectl apply -f -
                        kubectl apply -f k8s/monitoring.yaml
                        kubectl apply -f k8s/app.yaml
                        kubectl set image deployment/pharmacie-web \
                            nginx-app="$IMAGE_REPOSITORY:$IMAGE_TAG" \
                            --namespace pharmacie
                        kubectl rollout status deployment/pharmacie-web \
                            --namespace pharmacie --timeout=180s
                    '''
                }
            }
        }
    }

    post {
        success {
            sh 'docker image rm "$IMAGE_REPOSITORY:$IMAGE_TAG"'
        }
    }
}
