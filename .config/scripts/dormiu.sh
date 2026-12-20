#!/usr/bin/env bash

set -uo pipefail

# =============================
# Configurações
# =============================
STATE_FILE="${HOME}/.cache/sono-guard.json"
LOG_FILE="${HOME}/.cache/sono-guard.log"

NOTIFICATION_TIMEOUT=1800
RETRY_INTERVAL=30
IDLE_INTERVAL=300
MAX_ERROS=2

mkdir -p "${HOME}/.cache"

# =============================
# Verificação de dependências
# =============================
for cmd in jq notify-send date; do
  command -v "$cmd" >/dev/null 2>&1 || {
    echo "Erro: '$cmd' não encontrado." >&2
    exit 1
  }
done

# =============================
# Ambiente (D-Bus/Wayland)
# =============================
setup_environment() {
  local uid

  uid=$(id -u)

  export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$uid}"
  export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=$XDG_RUNTIME_DIR/bus}"
  export WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}"
}

# =============================
# Log
# =============================
log() {
  echo "[$(date -Iseconds)] $1" >>"$LOG_FILE"
}

# =============================
# Estado
# =============================
default_state() {
  echo '{"contador":0,"ultima_execucao":"","ultimo_reset":"","ultima_hora":"","erros":0,"ultimo_erro":"","tentativas_recuperacao":0}'
}

load_state() {
  if [[ -f "$STATE_FILE" ]]; then
    local content

    content=$(cat "$STATE_FILE" 2>/dev/null) || {
      log "Erro ao ler estado."
      echo "$(default_state)"
      return
    }

    if echo "$content" | jq -e . >/dev/null 2>&1; then
      echo "$content"
    else
      log "Estado corrompido. Resetando."
      default_state
    fi
  else
    default_state
  fi
}

save_state() {
  local tmp

  tmp=$(mktemp "${STATE_FILE}.XXXXXX")
  echo "$1" >"$tmp"
  mv "$tmp" "$STATE_FILE"
}

# =============================
# Reset diário
# =============================
check_daily_reset() {
  local hoje
  local ultimo_reset

  hoje=$(date +%F)
  ultimo_reset=$(echo "$state" | jq -r '.ultimo_reset // ""')

  if [[ "$ultimo_reset" != "$hoje" ]]; then
    state=$(echo "$state" | jq --arg d "$hoje" \
      '.contador = 0 |
             .ultimo_reset = $d |
             .erros = 0 |
             .ultimo_erro = "" |
             .tentativas_recuperacao = 0')

    save_state "$state"
    log "Reset diário efetuado."
  fi
}

# =============================
# Desligamento
# =============================
poweroff_system() {
  log "Desligando o sistema..."

  systemctl poweroff 2>/dev/null ||
    sudo systemctl poweroff 2>/dev/null ||
    log "ERRO CRÍTICO: Falha ao desligar."

  exit 0
}

# =============================
# Som de alerta
# =============================
play_sound() {
  local sounds=(
    "/usr/share/sounds/freedesktop/stereo/message.oga"
    "/usr/share/sounds/freedesktop/stereo/complete.oga"
    "/usr/share/sounds/freedesktop/stereo/bell.oga"
  )

  for sound in "${sounds[@]}"; do
    if [[ -f "$sound" ]]; then
      paplay "$sound" 2>/dev/null ||
        pw-play "$sound" 2>/dev/null ||
        true

      return
    fi
  done

  # Fallback: terminal bell
  echo -ne '\a'
}

# =============================
# Envio de notificação
#
# Quickshell fornece o servidor
# org.freedesktop.Notifications.
# =============================
send_notification() {
  local contador="$1"
  local resposta=""
  local exit_code=0

  # Toca som
  play_sound

  # Envia a notificação e ESPERA
  # pela resposta do usuário.
  resposta=$(
    timeout "$NOTIFICATION_TIMEOUT" notify-send \
      --wait \
      -u critical \
      -t 0 \
      -i "$HOME/Imagens/p_scripts/Clara.png" \
      -A "sim=😴 Sim" \
      -A "nao=✨ Ainda acordado!" \
      "🌙 Guardião do Sono" \
      "Você está com soninho? 😴
Confirmações: $contador" 2>/dev/null
  ) || exit_code=$?

  echo "$resposta"

  return "$exit_code"
}

# =============================
# Tratamento de sinais
# =============================
trap 'log "Script interrompido."; exit 0' SIGINT SIGTERM

# =============================
# Inicialização
# =============================
setup_environment

state=$(load_state)

check_daily_reset

log "Guardião do Sono iniciado."

# =============================
# Loop principal
# =============================
while true; do
  state=$(load_state)

  hour=$(date +%H)
  hora_atual=$(date +%Y%m%d%H)
  ultima_hora=$(echo "$state" | jq -r '.ultima_hora // ""')

  # Fora da janela (05h–22h)
  # Ativo somente entre 23:00 e 04:59.
  if ((10#$hour >= 5 && 10#$hour < 23)); then
    sleep "$IDLE_INTERVAL"
    continue
  fi

  # Já perguntou nesta hora
  if [[ "$ultima_hora" == "$hora_atual" ]]; then
    sleep "$RETRY_INTERVAL"
    continue
  fi

  contador=$(echo "$state" | jq '.contador')
  erros=$(echo "$state" | jq '.erros')

  # Verifica máximo de erros
  if ((erros >= MAX_ERROS)); then
    log "Máximo de erros ($MAX_ERROS) atingido. Aguardando próxima hora."

    state=$(echo "$state" |
      jq --arg h "$hora_atual" '.ultima_hora = $h')

    save_state "$state"

    sleep "$RETRY_INTERVAL"
    continue
  fi

  # =============================
  # Envia notificação
  # =============================
  exit_code=0

  resposta=$(send_notification "$contador") || exit_code=$?

  case "$exit_code" in

  # ==================================
  # Timeout
  # ==================================
  124)
    # Usuário não respondeu em 30 minutos.
    # Considera que dormiu e desliga.
    state=$(echo "$state" | jq \
      --arg h "$hora_atual" \
      --arg t "$(date -Iseconds)" \
      '.ultima_hora = $h |
                 .ultima_execucao = $t')

    save_state "$state"

    log "Timeout de notificação - desligando."

    poweroff_system
    ;;

  # ==================================
  # Notify-send executou normalmente
  # ==================================
  0)
    case "$resposta" in

    # ==========================
    # Usuário confirmou sono
    # ==========================
    sim)
      state=$(echo "$state" | jq \
        --arg t "$(date -Iseconds)" \
        --arg h "$hora_atual" \
        --argjson e 0 \
        --arg err "" \
        '.ultima_execucao = $t |
                         .ultima_hora = $h |
                         .erros = $e |
                         .ultimo_erro = $err')

      save_state "$state"

      log "Usuário confirmou sono - desligando."

      poweroff_system
      ;;

    # ==========================
    # Usuário ainda está acordado
    # ==========================
    nao)
      contador=$((contador + 1))

      state=$(echo "$state" | jq \
        --argjson c "$contador" \
        --arg t "$(date -Iseconds)" \
        --arg h "$hora_atual" \
        --argjson e 0 \
        --arg err "" \
        '.contador = $c |
                         .ultima_execucao = $t |
                         .ultima_hora = $h |
                         .erros = $e |
                         .ultimo_erro = $err')

      save_state "$state"

      log "Usuário acordado. Contador: $contador"
      ;;

    # ==========================
    # Notificação fechada sem ação
    # ==========================
    "")
      log "Notificação fechada sem ação."
      ;;

    # ==========================
    # Resposta desconhecida
    # ==========================
    *)
      log "Resposta desconhecida: '$resposta'"
      ;;

    esac
    ;;

  # ==================================
  # Erro do notify-send
  # ==================================
  1)
    erros=$((erros + 1))

    state=$(echo "$state" | jq \
      --argjson e "$erros" \
      --arg err "notify-send falhou (exit: 1)" \
      --arg t "$(date -Iseconds)" \
      '.erros = $e |
                 .ultimo_erro = $err |
                 .ultima_execucao = $t')

    save_state "$state"

    log "notify-send falhou (erros: $erros/$MAX_ERROS). Tentará novamente no próximo ciclo."
    ;;

  # ==================================
  # Outros erros
  # ==================================
  *)
    erros=$((erros + 1))

    state=$(echo "$state" | jq \
      --argjson e "$erros" \
      --arg err "exit não tratado: $exit_code" \
      --arg t "$(date -Iseconds)" \
      '.erros = $e |
                 .ultimo_erro = $err |
                 .ultima_execucao = $t')

    save_state "$state"

    log "Erro não tratado (exit: $exit_code, erros: $erros/$MAX_ERROS)."
    ;;

  esac

  sleep "$RETRY_INTERVAL"
done
