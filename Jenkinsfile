// Jenkins pipeline: same flow as .github/workflows/deploy.yml
//   Checkout -> Build images -> Push to Docker Hub -> SSH to EC2 and run scripts/deploy.sh
//
// Jenkins credentials required (Manage Jenkins -> Credentials):
//   dockerhub   : "Username with password"  (Docker Hub username + access token)
//   ec2-ssh     : "SSH Username with private key" (user ubuntu + deploy key)
pipeline {
    agent any

    environment {
        DOCKERHUB = credentials('dockerhub')          // gives DOCKERHUB_USR and DOCKERHUB_PSW
        // Jenkins runs in a container on the same EC2 -> reach the host through the Docker gateway.
        // If Jenkins runs on another machine, put the EC2 public IP here instead.
        EC2_HOST  = 'host.docker.internal'
        EC2_USER  = 'ubuntu'
        APP_URL   = 'https://todo-app.stephenlao.com'
    }

    options {
        disableConcurrentBuilds()                       // never two deploys at once
        buildDiscarder(logRotator(numToKeepStr: '20'))  // keep the last 20 builds
        timeout(time: 30, unit: 'MINUTES')
    }

    triggers {
        githubPush()    // build when GitHub sends a webhook (push)
    }

    stages {
        stage('Checkout') {
            steps {
                checkout scm
                script {
                    env.IMAGE_TAG      = "sha-${env.GIT_COMMIT.take(7)}"
                    env.BACKEND_IMAGE  = "${DOCKERHUB_USR}/mern-todo-backend"
                    env.FRONTEND_IMAGE = "${DOCKERHUB_USR}/mern-todo-frontend"
                }
                echo "Image tag: ${env.IMAGE_TAG}"
            }
        }

        stage('Build images') {
            steps {
                sh '''
                  docker build -t "$BACKEND_IMAGE:$IMAGE_TAG" -t "$BACKEND_IMAGE:latest" mern-todo-app/backend
                  docker build --build-arg REACT_APP_API_URL=/api \
                               -t "$FRONTEND_IMAGE:$IMAGE_TAG" -t "$FRONTEND_IMAGE:latest" mern-todo-app/frontend
                '''
            }
        }

        stage('Push to Docker Hub') {
            steps {
                sh '''
                  echo "$DOCKERHUB_PSW" | docker login -u "$DOCKERHUB_USR" --password-stdin
                  docker push "$BACKEND_IMAGE:$IMAGE_TAG"
                  docker push "$BACKEND_IMAGE:latest"
                  docker push "$FRONTEND_IMAGE:$IMAGE_TAG"
                  docker push "$FRONTEND_IMAGE:latest"
                '''
            }
        }

        stage('Deploy to EC2') {
            steps {
                sshagent(credentials: ['ec2-ssh']) {
                    sh '''
                      ssh -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15 \
                          "$EC2_USER@$EC2_HOST" \
                          "cd ~/mern-todo-app && git pull --ff-only && bash mern-todo-app/scripts/deploy.sh $IMAGE_TAG"
                    '''
                }
            }
        }

        stage('Check public URL') {
            steps {
                sh 'curl -fsS --retry 5 --retry-delay 5 "$APP_URL/api/health"'
            }
        }
    }

    post {
        always {
            sh 'docker logout || true'
        }
        success { echo "Deployed ${env.IMAGE_TAG} to ${env.APP_URL}" }
        failure { echo 'Pipeline FAILED - open the stage log above to see which step broke.' }
    }
}
