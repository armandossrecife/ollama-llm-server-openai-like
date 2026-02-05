# Explicação Técnica Detalhada do Script de Inicialização do Ollama

Vou explicar o script passo a passo, com foco técnico, boas práticas e comportamento em diferentes cenários.

---

## 🔧 **Cabeçalho e Configuração Inicial**

```bash
#!/bin/bash
set -euo pipefail
```

- **`#!/bin/bash`**: *Shebang* que define o interpretador como Bash (não `/bin/sh` POSIX puro).
- **`set -e`**: Aborta imediatamente se qualquer comando retornar código ≠ 0.
- **`set -u`**: Trata variáveis não definidas como erro fatal (`$VAR_INEXISTENTE` quebra a execução).
- **`set -o pipefail`**: Em pipelines (`cmd1 | cmd2`), falha se *qualquer* comando falhar (não apenas o último).

> ✅ **Boa prática**: Essa combinação (`-euo pipefail`) é padrão em scripts profissionais para evitar falhas silenciosas.

---

## ⚙️ **Seção de Configurações**

```bash
CONTAINER_NAME="ollama-server"
DEFAULT_PORT=11434
API_TIMEOUT=60
PID_FILE="/tmp/ollama-server.pid"
```

| Variável | Valor Padrão | Propósito |
|----------|--------------|-----------|
| `CONTAINER_NAME` | `"ollama-server"` | Nome do container Docker (caso usado) |
| `DEFAULT_PORT` | `11434` | Porta oficial do Ollama (não 8080 como no script original) |
| `API_TIMEOUT` | `60` | Tempo máximo de espera pela API (evita loops infinitos) |
| `PID_FILE` | `/tmp/ollama-server.pid` | Armazena PID do processo para gerenciamento futuro |

> ⚠️ **Nota**: A porta 11434 é a padrão do Ollama. Usar 8080 exigiria configuração extra via `OLLAMA_HOST`.

---

## 📦 **Funções Auxiliares**

### `log()`, `error()`, `warning()`, `success()`

```bash
log() {
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1"
}
```

- **Timestamp ISO 8601**: Facilita auditoria e correlação com logs do sistema.
- **Saída padronizada**: Todas as mensagens passam por `log()`, garantindo formato consistente.
- **`error()` redireciona para `stderr`** (`>&2`): Separa mensagens de erro da saída normal (importante para pipelines).

### `is_port_available()`

```bash
is_port_available() {
  local port=$1
  if command -v nc &>/dev/null; then
    nc -z localhost "$port" &>/dev/null && return 1 || return 0
  elif command -v lsof &>/dev/null; then
    lsof -i ":$port" &>/dev/null && return 1 || return 0
  else
    warning "Não foi possível verificar porta $port (nc/lsof não disponíveis)"
    return 0
  fi
}
```

- **`nc -z`**: Testa conectividade TCP sem enviar dados (`-z` = *zero-I/O mode*).
- **`lsof -i ":$port"`**: Lista processos usando a porta (mais confiável em macOS).
- **Lógica invertida**: `return 0` = porta livre (sucesso no shell); `return 1` = ocupada.
- **Fallback gracioso**: Se nenhuma ferramenta estiver disponível, avisa mas continua (não trava).

### `is_ollama_running()`

```bash
is_ollama_running() {
  if pgrep -x "ollama" &>/dev/null; then
    echo "process"
    return 0
  fi

  if command -v docker &>/dev/null && docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "container"
    return 0
  fi

  return 1
}
```

- **`pgrep -x "ollama"`**: Busca processo com nome *exato* "ollama" (evita falsos positivos como "ollama-helper").
- **Detecção híbrida**: Suporta tanto instalação nativa quanto container Docker.
- **Saída explícita**: Retorna string (`"process"` ou `"container"`) para decisão contextualizada no `case`.

> 💡 **Por que não usar `systemctl`?** O Ollama geralmente roda como daemon gerenciado pelo próprio binário, não pelo systemd (exceto em algumas distribuições Linux).

### `check_prerequisites()`

```bash
if [[ "$OSTYPE" != "linux-gnu"* && "$OSTYPE" != "darwin"* ]]; then
  error "Sistema operacional não suportado: $OSTYPE"
fi
```

- **`$OSTYPE`**: Variável automática do Bash:
  - Linux: `linux-gnu`, `linux-musl`, etc.
  - macOS: `darwin*`
- **Verifica binários críticos**:
  - `ollama`: Necessário para iniciar o servidor.
  - `curl`: Necessário para health check da API.

---

## 🚀 **Fluxo Principal de Execução**

### 1. Verificação de pré-requisitos

```bash
check_prerequisites
```

Interrompe a execução imediatamente se:
- Sistema não for Linux/macOS
- Ollama ou curl não estiverem instalados

### 2. Detecção de instância já em execução

```bash
if status=$(is_ollama_running); then
  case "$status" in
    process) ... ;;
    container) ... ;;
  esac
  exit 0
fi
```

- **Captura saída da função** em `status` via *command substitution* (`$(...)`).
- **`case` para tratamento específico**:
  - Processo nativo: Mostra PID real (`pgrep -x ollama | head -1`)
  - Container: Informa nome do container
- **Exit 0**: Sucesso silencioso (não é erro estar já rodando).

### 3. Verificação de porta disponível

```bash
if ! is_port_available "$DEFAULT_PORT"; then
  error "Porta $DEFAULT_PORT está ocupada..."
fi
```

Evita colisão de portas antes de iniciar o processo.

### 4. Inicialização do servidor

```bash
nohup ollama serve > /tmp/ollama-server.log 2>&1 &
SERVER_PID=$!
echo "$SERVER_PID" > "$PID_FILE"
```

- **`nohup`**: Ignora sinal `SIGHUP` (permite sobreviver ao fechar terminal).
- **Redirecionamento**:
  - `>`: stdout para arquivo de log
  - `2>&1`: stderr mesclado com stdout
- **`&`**: Executa em background.
- **`$!`**: Captura PID do último processo em background.
- **`PID_FILE`**: Permite `kill $(cat /tmp/ollama-server.pid)` futuramente.

> ⚠️ **Atenção**: `/tmp` é volátil. Em produção, use `/var/run/` com permissões adequadas.

### 5. Health check com timeout

```bash
start_time=$(date +%s)
until curl -s --max-time 2 http://localhost:${DEFAULT_PORT}/api/tags >/dev/null; do
  elapsed=$(( $(date +%s) - start_time ))
  if [ $elapsed -ge $API_TIMEOUT ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    rm -f "$PID_FILE"
    error "Timeout..."
  fi
  sleep 2
done
```

- **`/api/tags`**: Endpoint oficial do Ollama para listar modelos (não `/v1/models`, que é para compatibilidade OpenAI).
- **`--max-time 2`**: Evita travamento do `curl` em falhas de rede.
- **Timeout progressivo**: Calcula tempo decorrido com aritmética de shell (`$(( ))`).
- **Limpeza em falha**: Mata processo e remove PID file antes de abortar.

### 6. Mensagens finais

```bash
success "Servidor Ollama iniciado com sucesso! (PID: $SERVER_PID)"
log "📄 Logs: tail -f /tmp/ollama-server.log"
log "🔍 Teste: curl http://localhost:${DEFAULT_PORT}/api/tags"
log "💡 Dica: Para parar o servidor, execute: pkill -f 'ollama serve'"
```

- **Instruções acionáveis**: Usuário sabe exatamente o que fazer a seguir.
- **`pkill -f`**: Mata processo pelo comando completo (útil se PID file for perdido).

---

## 🔍 **Correções Críticas vs. Script Original**

| Problema no Original | Correção no Novo Script |
|----------------------|-------------------------|
| `ollama server` (comando inválido) | `ollama serve` (comando correto) |
| Porta 8080 (não padrão) | Porta 11434 (padrão oficial) |
| Endpoint `/v1/models` (OpenAI) | `/api/tags` (API nativa Ollama) |
| Sem verificação de status prévia | Detecção inteligente de processo/container |
| Sem timeout no health check | Timeout configurável com limpeza |
| Logs em `~/.ollama/logs/` (não confiável) | Logs centralizados em `/tmp/ollama-server.log` |

---

## 🧪 **Comportamento em Cenários Reais**

| Cenário | Comportamento |
|---------|---------------|
| **Primeira execução** | Inicia processo, aguarda API, mostra PID e instruções |
| **Já rodando como processo** | Detecta via `pgrep`, informa PID, sai com sucesso (`exit 0`) |
| **Porta ocupada** | Aborta com mensagem clara antes de tentar iniciar |
| **Falha na inicialização** | Mata processo após timeout, remove PID file, mostra local do log |
| **Sistema sem `nc`/`lsof`** | Avança com aviso (não trava), confia no health check do curl |
| **macOS sem `pgrep`** | `pgrep` existe no macOS por padrão (parte do BSD userland) |

---

## ✅ **Boas Práticas Implementadas**

1. **Modo estrito do shell** (`set -euo pipefail`)
2. **Separação de responsabilidades** (funções com escopo único)
3. **Tratamento de erros explícito** (mensagens claras + exit codes)
4. **Portabilidade** (evita comandos GNU-specific em favor de POSIX/BSD)
5. **Autodocumentação** (variáveis com nomes significativos, comentários estratégicos)
6. **Defensividade** (verificações prévias antes de ações destrutivas)
7. **Usabilidade** (mensagens com emojis para scannability, instruções práticas)

Este script é adequado para uso em ambientes de desenvolvimento e pode ser adaptado para produção com pequenos ajustes (ex: logs em `/var/log`, systemd service wrapper).