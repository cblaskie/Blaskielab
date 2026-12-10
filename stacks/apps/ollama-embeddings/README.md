# Ollama embeddings for OpenClaw

Independent CPU-only Ollama stack for semantic memory on Vault. Existing GPU Ollama and Open WebUI services are not changed. Both containers use the same image digest currently pinned for Ollama in Blaskielab. No published ports, Traefik router, GPU devices or production credentials.

## Deploy remotely in Komodo

Create a stack on Vault named ollama-embeddings from Blaskielab main, run directory stacks/apps/ollama-embeddings, Compose file docker-compose.yaml. No .env values are needed. Deploy this stack **before** the updated OpenClaw stack or onboarding. Compose creates openclaw_ai_net, an internal bridge shared with OpenClaw, and a separate default bridge for the Ollama server's model-download egress. Do not attach unrelated services to openclaw_ai_net; Ollama's local API is unauthenticated.

The server automatically initializes its model store under /mnt/user/appdata/ollama-embeddings. The init service waits for the server and downloads nomic-embed-text only if absent. An exited init container with exit code 0 is expected. Inspect its logs in Komodo to confirm model availability; the server health check only verifies that Ollama is responding, not that model initialization succeeded.

The server has a 2 CPU quota and 2 GiB memory limit, one parallel request and one loaded model. The limits are starting points, not measured performance. If model loading fails due to memory, inspect the logs before changing limits. Do not enable GPU access.

## OpenClaw

After OpenClaw onboarding is complete, configure memory search using the Ollama provider, model nomic-embed-text and base URL http://ollama-embeddings:11434 (no /v1 suffix). For the local unauthenticated server, use the nonsecret marker ollama-local if an API key is required. Keep the primary model and OAuth settings unchanged. See the OpenClaw README for the commands. The embedding request itself remains local; retrieved memory may be sent to the selected primary model.

Do not remove the embeddings stack/network while OpenClaw uses it. If retiring this stack, detach OpenClaw from the external network in its Compose model and recreate its gateway first. Use normal in-place Compose deploys instead of tearing down the shared network during updates.

## Optional checks on Vault

```sh
docker logs ollama-embeddings-init
docker exec -e OLLAMA_HOST=127.0.0.1:11434 ollama-embeddings ollama list
docker stats --no-stream ollama-embeddings
```

- https://docs.openclaw.ai/providers/ollama/advanced
- https://docs.ollama.com/faq
