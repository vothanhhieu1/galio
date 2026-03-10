# Venizia Infrastructure

Infrastructure components: Docker Registry, remote host setup, and operations.

## Documentation

Documentation is built with [VitePress](https://vitepress.dev/).

```bash
# Install dependencies
npm install

# Start dev server (http://localhost:5173)
npm run docs:dev

# Build for production
npm run docs:build

# Preview production build
npm run docs:preview
```

## Components

| Component | Description |
|-----------|-------------|
| [registry/](registry/) | Private Docker image registry (HTTPS, auth, web UI, MinIO) |
| [setup/](setup/) | Remote host setup scripts (zsh, Docker, vim) |
| [docs/](docs/) | VitePress documentation site |
