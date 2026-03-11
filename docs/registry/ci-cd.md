# CI/CD Integration

Examples for pushing images to the private registry from popular CI/CD platforms.

## Prerequisites

- Registry URL: `https://REGISTRY_DOMAIN` (e.g. `https://registry.example.com`)
- Credentials: username and password from `generate-auth.sh`

Store credentials as CI/CD secrets (e.g. `REGISTRY_USERNAME`, `REGISTRY_PASSWORD`).

---

## GitHub Actions

```yaml
jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Login to registry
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

**Secrets:** `REGISTRY_USERNAME`, `REGISTRY_PASSWORD`  
**Variables:** `REGISTRY_DOMAIN` (e.g. `registry.example.com`)

---

## GitLab CI

```yaml
variables:
  REGISTRY: registry.example.com
  IMAGE: $REGISTRY/myapp

build-and-push:
  image: docker:24
  services:
    - docker:24-dind
  variables:
    DOCKER_TLS_CERTDIR: "/certs"
  before_script:
    - echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin $REGISTRY
  script:
    - docker build -t $IMAGE:$CI_COMMIT_SHA -t $IMAGE:latest .
    - docker push $IMAGE:$CI_COMMIT_SHA
    - docker push $IMAGE:latest
```

**CI/CD Variables (masked):** `REGISTRY_USERNAME`, `REGISTRY_PASSWORD`

---

## Jenkins

```groovy
pipeline {
    agent any
    environment {
        REGISTRY = 'registry.example.com'
        REGISTRY_CREDENTIALS = credentials('registry-credentials-id')
    }
    stages {
        stage('Build and Push') {
            steps {
                sh '''
                    docker login -u $REGISTRY_CREDENTIALS_USR -p $REGISTRY_CREDENTIALS_PSW $REGISTRY
                    docker build -t $REGISTRY/myapp:${BUILD_NUMBER} -t $REGISTRY/myapp:latest .
                    docker push $REGISTRY/myapp:${BUILD_NUMBER}
                    docker push $REGISTRY/myapp:latest
                '''
            }
        }
    }
}
```

**Credentials:** Add "Username and password" with ID `registry-credentials-id`.

---

## Generic (Docker login)

```bash
# Login
echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin registry.example.com

# Tag and push
docker tag myapp:latest registry.example.com/myapp:latest
docker push registry.example.com/myapp:latest
```

---

## Pull in Deployment

```bash
echo "$REGISTRY_PASSWORD" | docker login -u "$REGISTRY_USERNAME" --password-stdin registry.example.com
docker pull registry.example.com/myapp:latest
docker run -d --name myapp registry.example.com/myapp:latest
```

---

## Multi-Architecture Builds

Build and push images for both `linux/amd64` and `linux/arm64` using `docker buildx`.

### GitHub Actions

```yaml
jobs:
  build-and-push:
    runs-on: ubuntu-latest
    steps:
      - uses: actions/checkout@v4

      - name: Set up QEMU
        uses: docker/setup-qemu-action@v3

      - name: Set up Docker Buildx
        uses: docker/setup-buildx-action@v3

      - name: Login to registry
        uses: docker/login-action@v3
        with:
          registry: ${{ vars.REGISTRY_DOMAIN }}
          username: ${{ secrets.REGISTRY_USERNAME }}
          password: ${{ secrets.REGISTRY_PASSWORD }}

      - name: Build and push multi-arch
        uses: docker/build-push-action@v6
        with:
          context: .
          platforms: linux/amd64,linux/arm64
          push: true
          tags: |
            ${{ vars.REGISTRY_DOMAIN }}/myapp:${{ github.sha }}
            ${{ vars.REGISTRY_DOMAIN }}/myapp:latest
```

### Generic (CLI)

```bash
# Create a builder with multi-platform support
docker buildx create --use --name multiarch

# Build and push in one step
docker buildx build \
  --platform linux/amd64,linux/arm64 \
  --tag registry.example.com/myapp:latest \
  --push \
  .
```

> **Note:** The target host must support the pushed architecture. Running an `arm64` image on an `amd64` host requires QEMU emulation.
