# Instruções

Esta solução contem os seguintes componentes:

1. Script de inicialização do serviço local do Ollama (precisa ter o ollama instalado na sua máquina local).
2. Container com a imagem da aplicação backend referente a API de inferência do(s) modelo(s) LLM
3. Container com a imagem da aplicação frontend referente ao chatbot de usuários que consomem um modelo selecionado

A aplicação é executada via Docker Compose.

## Execução completa da solução

Inicializa toda a solução (Servidor LLM + Api de Inferência + Frontend)

```bash
./start-all.sh
```

Deverá exibir o seguinte conteúdo:

```bash
$ ollama-server-api-chat % ./start-all.sh 
🚀 Iniciando servidor Ollama...
[2026-02-03 18:54:06] 🚀 Iniciando verificação do servidor Ollama...
[2026-02-03 18:54:06] 🔄 Iniciando servidor Ollama na porta 11434...
[2026-02-03 18:54:06] ⏳ Aguardando API responder em http://localhost:11434...
[2026-02-03 18:54:08] ✅ Servidor Ollama iniciado com sucesso! (PID: 6011)
[2026-02-03 18:54:08] 📄 Logs: tail -f /tmp/ollama-server.log
[2026-02-03 18:54:08] 🔍 Teste: curl http://localhost:11434/api/tags
[2026-02-03 18:54:08] 💡 Dica: Para parar o servidor, execute: pkill -f 'ollama serve'
🚀 Iniciando aplicação backend (FastAPI) + frontend (Flask)...
[+] Running 2/2
 ✔ Container mlx-backend   Started                                                                                                                                                                 0.1s 
 ✔ Container mlx-frontend  Started                                                                                                                                                                 0.2s 
✅ Tudo pronto!
   Frontend:     http://localhost:5001
   Backend:      http://localhost:8000/docs
   Servidor LLM: http://localhost:8080/v1/models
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

## Mais detalhes

Acesse [relatório técnico](https://github.com/armandossrecife/ollama-llm-server-openai-like/blob/main/docs/report.md)
