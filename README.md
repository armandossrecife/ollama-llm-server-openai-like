# Instruções

## Execução completa da solução

Inicializa toda a solução (Servidor LLM + Api de Inferência + Frontend)

```bash
./start-all.sh
```

## Inicialização componente por componente

Inicia o Servidor (Ollama) do Modelo LLM

```bash
./start-ollama-server.sh
```

### Containers das aplicações (backend e frontend)

1. Pare os containers atuais (caso os containers dessa solução estejam em execução)
```bash
docker compose down
```

2. Reconstrua os containers (no caso de ajustes nos arquivos Dockerfile)
```bash
docker compose build --no-cache
```

3. Suba os containers com a nova configuração
```bash
docker compose up -d
```

## Acompanhar o log dos containers

```bash
docker compose logs -f
```

## Liste os containers dessa solução

```bash
docker compose ps -a
```