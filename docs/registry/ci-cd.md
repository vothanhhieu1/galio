---
title: CI/CD Integration
description: Push Docker images to your private registry from GitHub Actions, GitLab CI, Jenkins, and more.
---

# CI/CD Integration

Push images to your private registry from any CI/CD platform using standard Docker login.

## Prerequisites

| Requirement | Value |
|-------------|-------|
| Registry URL | `https://registry.example.com` |
| Username | From `./scripts/generate-auth.sh` |
| Password | From `./scripts/generate-auth.sh` |

Store credentials as **masked CI/CD secrets** — never hardcode them in pipeline files.

## GitHub Actions

### Single-arch build and push

```yaml
jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Login
        uses: docker/login-action@v3
        with:
          registry: ${{ vars.REGISTRY_DOMAIN }}
          username: ${{ secrets.REGISTRY_USERNAME }}
          password: ${{ secrets.REGISTRY_PASSWORD }}

      - name: Build and push
        uses: docker/build-push-action@v6
        with:
          context: .
          push: true
          tags: |
            ${{ vars.REGISTRY_DOMAIN }}/myapp:${{ github.sha }}
            ${{ vars.REGISTRY_DOMAIN }}/myapp:latest
```

**Setup:** Add `REGISTRY_DOMAIN` as a variable and `REGISTRY_USERNAME` / `REGISTRY_PASSWORD` as secrets.

### Multi-architecture build

```yaml
jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Set up QEMU
        uses: docker/setup-qemu-action@v3

      - name: Set up Buildx
        uses: docker/setup-buildx-action@v3

      - name: Login
        uses: docker/login-action@v3
        with:
          registry: ${{ vars.REGISTRY_DOMAIN }}
          username: ${{ secrets.REGISTRY_USERNAME }}
          password: ${{ secrets.REGISTRY_PASSWORD }}

      - name: Build and push (multi-arch)
        uses: docker/build-push-action@v6
        with:
          context: .
          platforms: linux/amd64,linux/arm64
          push: true
          tags: |
            ${{ vars.REGISTRY_DOMAIN }}/myapp:${{ github.sha }}
            ${{ vars.REGISTRY_DOMAIN }}/myapp:latest
```

## GitLab CI

```yaml
variables:
  REGISTRY: registry.example.com
  IMAGE: $REGISTRY/myapp

build-and-push:
  image: docker:27
  services:
    - docker:27-dind
  variables:
    DOCKER_TLS_CERTDIR: "/certs"
  before_script:
    - echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin $REGISTRY
  script:
    - docker build -t $IMAGE:$CI_COMMIT_SHA -t $IMAGE:latest .
    - docker push $IMAGE:$CI_COMMIT_SHA
    - docker push $IMAGE:latest
```

**Setup:** Add `REGISTRY_USERNAME` and `REGISTRY_PASSWORD` as masked CI/CD variables.

## Jenkins

```groovy
pipeline {
    agent any
    environment {
        REGISTRY = 'registry.example.com'
        CREDS = credentials('registry-creds')
    }
    stages {
        stage('Build & Push') {
            steps {
                sh '''
                    echo "$CREDS_PSW" | docker login -u "$CREDS_USR" --password-stdin $REGISTRY
                    docker build -t $REGISTRY/myapp:${BUILD_NUMBER} -t $REGISTRY/myapp:latest .
                    docker push $REGISTRY/myapp:${BUILD_NUMBER}
                    docker push $REGISTRY/myapp:latest
                '''
            }
        }
    }
    post {
        always {
            sh 'docker logout $REGISTRY'
        }
    }
}
```

**Setup:** Add credentials with ID `registry-creds` (Username + Password type).

## Generic

```bash
# Login
echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin registry.example.com

# Tag and push
docker tag myapp:latest registry.example.com/myapp:latest
docker push registry.example.com/myapp:latest

# Always logout in scripts
docker logout registry.example.com
```

## Multi-Arch Builds (CLI)

```bash
# One-time: create a multi-platform builder
docker buildx create --use --name multiarch

# Build and push for amd64 + arm64
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --tag registry.example.com/myapp:latest \
  --push \
  .
```

::: info QEMU for cross-compilation
When building `arm64` on an `amd64` host (or vice versa), install QEMU emulation:
```bash
docker run --privileged --rm tonistiigi/binfmt --install all
```
:::

## Pull in Deployment

```bash
echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin registry.example.com
docker pull registry.example.com/myapp:latest
docker run -d --name myapp registry.example.com/myapp:latest
```
