# My AI App

## 1. Visão geral

### 1.1 Objetivo

A aplicação fornece uma experiência de IA generativa para usuários autenticados: após login, o usuário acessa um **dashboard** com visão de uso e histórico de seus chats salvos previamente, cria **chats** e envia **mensagens** para um **modelo LLM** configurado, recebendo respostas e mantendo o histórico persistido.

### 1.2 Escopo

Inclui:

* Autenticação (registro/login/logout, refresh token, recuperação de senha – opcional)
* Dashboard do usuário (métricas, últimos chats, status)
* CRUD de chats e mensagens
* Integração com provedor LLM (OpenAI-like, Ollama, vLLM, etc.)
* Observabilidade (logs, métricas, tracing – recomendado)
* Controles de segurança (rate limiting, RBAC básico, auditoria)

Não inclui (opcional):

* Billing/pagamentos
* Times/organizações multi-tenant avançadas
* Fine-tuning/treino de modelos

## 2. Personas e requisitos

### 2.1 Perfis

* **Usuário**: cria e gerencia seus chats, visualiza histórico e consumo.
* **Admin** (opcional): configura modelos, vê uso agregado, gerencia usuários.

### 2.2 Requisitos funcionais

* RF01: usuário pode se registrar e autenticar
* RF02: usuário autenticado acessa dashboard
* RF03: usuário pode criar/listar/renomear chats
* RF04: usuário envia mensagem e recebe resposta do LLM
* RF05: histórico do chat fica persistido e consultável
* RF06: aplicação permite configurar modelo (global ou por usuário) e parâmetros (temperatura, max_tokens etc.)
* RF07: logs e métricas de uso por usuário/chat

### 2.3 Requisitos não funcionais

* NFR01: segurança (JWT, hashing de senha, proteção contra brute force)
* NFR02: desempenho (streaming opcional; baixa latência percebida)
* NFR03: escalabilidade (stateless API; banco separado; cache opcional)
* NFR04: auditabilidade (trilha de auditoria: quem acessou o quê)
* NFR05: observabilidade (métricas e logs estruturados)

## 3. Arquitetura

### 3.1 Componentes (visão lógica)

* **Frontend Web (Dashboard + Chat UI)**

  * Login, dashboard, listagem de chats, tela de chat
  * Consome API via HTTPS
* **Backend API**

  * Auth (tokens), Users, Chats, Messages
  * Orquestra chamadas ao LLM
* **Serviço LLM (Inference)**

  * Pode ser OpenAI-like, Ollama, vLLM, etc.
  * Suporta modo streaming (opcional)
* **Banco de dados**

  * Persistência de usuários, chats, mensagens, eventos
* **Observabilidade**

  * Logs + métricas + tracing (Prometheus/Grafana/OTel)

### 3.2 Fluxos principais

**Fluxo A: Login**

1. Frontend envia credenciais
2. Backend valida e retorna access token + refresh token
3. Frontend armazena tokens e passa em chamadas subsequentes

**Fluxo B: Criar chat**

1. Frontend chama `POST /chats`
2. Backend cria chat associado ao usuário
3. Retorna `chat_id`

**Fluxo C: Pergunta e resposta**

1. Frontend chama `POST /chats/{chat_id}/messages` com a pergunta
2. Backend salva mensagem do usuário
3. Backend chama LLM (com contexto do chat)
4. Backend salva resposta do assistente
5. Frontend renderiza resposta (streaming opcional)

---

## 4. Modelo de dados (mínimo)

### 4.1 Entidades

**User**

* id (uuid)
* name
* email (unique)
* password_hash
* role (user/admin)
* created_at, last_login_at
* status (active/blocked)

**Chat**

* id (uuid)
* user_id (fk)
* title
* model_id (opcional: modelo escolhido)
* created_at, updated_at

**Message**

* id (uuid)
* chat_id (fk)
* role (user/assistant/system)
* content (text)
* tokens_in, tokens_out (opcional)
* created_at

**ModelConfig** (opcional)

* id
* name (ex: “qwen2.5”, “llama3”)
* provider (ollama/vllm/openai-like)
* endpoint/base_url
* default_params (json)

**AuditEvent** (opcional, recomendado)

* id
* user_id
* action (LOGIN, CREATE_CHAT, SEND_MESSAGE…)
* metadata (json)
* created_at

---

## 5. API (contratos sugeridos)

### 5.1 Autenticação

* `POST /auth/register`
* `POST /auth/login`
* `POST /auth/refresh`
* `POST /auth/logout` (opcional)
* `GET /me`

### 5.2 Chats

* `POST /chats` (cria chat)
* `GET /chats` (lista chats do usuário)
* `GET /chats/{chat_id}` (detalhe + mensagens paginadas)
* `PATCH /chats/{chat_id}` (renomear/arquivar)
* `DELETE /chats/{chat_id}` (opcional)

### 5.3 Mensagens / Inferência

* `POST /chats/{chat_id}/messages`

  * body: `{ "content": "...", "stream": false, "params": { "temperature": 0.7 } }`
  * response (não-stream): `{ "assistant_message": {...}, "usage": {...} }`
* `POST /chats/{chat_id}/messages:stream` (opcional SSE)

  * SSE: eventos com tokens parciais + evento final com usage

### 5.4 Dashboard

* `GET /dashboard/summary`

  * últimos chats, contagem de mensagens, consumo estimado (se houver)

---

## 6. Integração com LLM

### 6.1 Estratégia de provider

Implementar uma interface única do tipo:

* `generate(messages, params) -> response`
* `stream(messages, params) -> iterator(chunks)`

Providers:

* OpenAI-like (compatível com `/v1/chat/completions` ou `/v1/responses`)
* Ollama (API local)
* vLLM (OpenAI-compatible server)

### 6.2 Montagem de contexto

* Buscar últimas N mensagens do chat
* Inserir “system prompt” institucional (políticas/identidade)
* Aplicar truncamento por tokens (janela de contexto)

---

## 7. Segurança

* Senhas com hash forte (bcrypt/argon2)
* JWT com expiração curta + refresh token
* CORS restritivo
* Rate limiting (por IP e por usuário)
* Proteção contra prompt injection (políticas, separação system/user, validações)
* Auditoria de ações sensíveis
* RBAC (admin x user)

---

## 8. Observabilidade e operação

### 8.1 Logs

* Logs estruturados (JSON) com `request_id`, `user_id`, `chat_id`
* Redação (mask) de dados sensíveis

### 8.2 Métricas

* Latência por endpoint
* Erros (4xx/5xx)
* Tempo de resposta do LLM
* Tokens/s, tokens por usuário, custo estimado (se aplicável)
* Conexões ativas em streaming (se houver)

### 8.3 Tracing

* OpenTelemetry com spans: API → LLM → DB

---

## 9. Configuração e variáveis de ambiente (exemplo)

* `APP_ENV=prod|dev`
* `DATABASE_URL=...`
* `JWT_SECRET=...`
* `JWT_EXPIRES_MIN=15`
* `REFRESH_SECRET=...`
* `LLM_PROVIDER=ollama|vllm|openai_like`
* `LLM_BASE_URL=http://...`
* `LLM_MODEL_NAME=...`
* `DEFAULT_TEMPERATURE=0.7`
* `MAX_TOKENS=1024`

---

## 10. Implantação (alto nível)

### 10.1 Topologia

* Frontend: container estático (Nginx) ou Next/Vite
* Backend: container (FastAPI/Flask/etc.) stateless
* DB: Postgres
* LLM: serviço separado (Ollama/vLLM)
* Reverse proxy: Nginx/Traefik
* Observabilidade: Prometheus/Grafana/Loki (opcional)

### 10.2 Boas práticas

* Migrations do banco (Alembic/Flyway)
* Health checks (`/health`, `/ready`)
* Secrets via Vault/SSM/K8s Secrets
* Backup do DB

---

## 11. Testes

* Unitários: serviços (auth, chat, provider LLM)
* Integração: API + DB + mock do LLM
* E2E: fluxo login → chat → mensagem
* Carga: concorrência em `POST /messages` e streaming

---

## 12. Roadmap (opcional)

* Streaming SSE
* Memória longa (resumo automático por chat)
* Tags/favoritos
* Exportar chat (md/pdf)
* Workspace multiusuário
* Guardrails e moderação institucional