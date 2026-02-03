#!/bin/bash
set -euo pipefail  # Modo estrito: aborta em erro, variáveis não definidas e pipelines com falha

# ========================================
# Configurações
# ========================================
CONTAINER_NAME="ollama-server"
DEFAULT_PORT=11434  # Porta padrão do Ollama
API_TIMEOUT=60      # Timeout máximo para aguardar API (segundos)
PID_FILE="/tmp/ollama-server.pid"

# ========================================
# Funções auxiliares
# ========================================

log() {
  echo "[$(date +'%Y-%m-%d %H:%M:%S')] $1"
}

error() {
  log "❌ ERRO: $1" >&2
  exit 1
}

warning() {
  log "⚠️  AVISO: $1"
}

success() {
  log "✅ $1"
}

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

is_ollama_running() {
  # Verifica processo nativo
  if pgrep -x "ollama" &>/dev/null; then
    echo "process"
    return 0
  fi

  # Verifica container Docker (se disponível)
  if command -v docker &>/dev/null && docker ps --format '{{.Names}}' | grep -q "^${CONTAINER_NAME}$"; then
    echo "container"
    return 0
  fi

  return 1
}

check_prerequisites() {
  # Verifica sistema operacional
  if [[ "$OSTYPE" != "linux-gnu"* && "$OSTYPE" != "darwin"* ]]; then
    error "Sistema operacional não suportado: $OSTYPE"
  fi

  # Verifica instalação do Ollama
  if ! command -v ollama &>/dev/null; then
    error "Ollama não encontrado. Instale em: https://ollama.com/download"
  fi

  # Verifica curl
  if ! command -v curl &>/dev/null; then
    error "curl não encontrado. Instale com 'brew install curl' (macOS) ou 'apt install curl' (Linux)"
  fi
}

# ========================================
# Início da execução
# ========================================

log "🚀 Iniciando verificação do servidor Ollama..."

check_prerequisites

# Verifica se já está rodando
if status=$(is_ollama_running); then
  case "$status" in
    process)
      success "Servidor Ollama já está em execução como processo nativo (PID: $(pgrep -x ollama | head -1))"
      ;;
    container)
      success "Servidor Ollama já está em execução no container Docker: $CONTAINER_NAME"
      ;;
  esac
  log "🔍 Teste a API com: curl http://localhost:${DEFAULT_PORT}/api/tags"
  exit 0
fi

# Verifica disponibilidade da porta
if ! is_port_available "$DEFAULT_PORT"; then
  error "Porta $DEFAULT_PORT está ocupada. Encerre o processo existente ou use outra porta com OLLAMA_HOST."
fi

# Inicia o servidor em background
log "🔄 Iniciando servidor Ollama na porta $DEFAULT_PORT..."
nohup ollama serve > /tmp/ollama-server.log 2>&1 &
SERVER_PID=$!
echo "$SERVER_PID" > "$PID_FILE"

# Aguarda API ficar disponível
log "⏳ Aguardando API responder em http://localhost:${DEFAULT_PORT}..."
start_time=$(date +%s)

until curl -s --max-time 2 http://localhost:${DEFAULT_PORT}/api/tags >/dev/null 2>&1; do
  elapsed=$(( $(date +%s) - start_time ))
  if [ $elapsed -ge $API_TIMEOUT ]; then
    kill "$SERVER_PID" 2>/dev/null || true
    rm -f "$PID_FILE"
    error "Timeout ao aguardar API após $API_TIMEOUT segundos. Verifique logs em /tmp/ollama-server.log"
  fi
  sleep 2
done

success "Servidor Ollama iniciado com sucesso! (PID: $SERVER_PID)"
log "📄 Logs: tail -f /tmp/ollama-server.log"
log "🔍 Teste: curl http://localhost:${DEFAULT_PORT}/api/tags"
log "💡 Dica: Para parar o servidor, execute: pkill -f 'ollama serve'"

exit 0