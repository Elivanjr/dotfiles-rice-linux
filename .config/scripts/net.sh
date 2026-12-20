#!/usr/bin/env bash
#
# net.sh — monitor de conexão (Hyprland + SwayNC)
# Notifica UMA vez a cada mudança de estado: online / lenta / offline.

# ---------------- configuração ----------------
HOSTS=("8.8.8.8" "1.1.1.1") # testa na ordem; basta 1 responder p/ estar online
LIMITE=300                  # ms — acima disso = "lento"
INTERVALO=2                 # s  — pausa ENTRE checagens (o ping soma até ~2s)
FALHAS_OFF=3                # falhas SEGUIDAS p/ confirmar "offline"
FALHAS_LENTO=2              # lentidões SEGUIDAS p/ confirmar "lento"

ICON_DIR="$HOME/.config/scripts/media/Net"
AUDIO="$HOME/.config/hypr/scripts/mesaSom/vine.ogg"

# ------------- trava: 1 instância só ----------
LOCK="${XDG_RUNTIME_DIR:-/tmp}/net-monitor.$UID.lock"
exec 9>"$LOCK" || exit 1
flock -n 9 || exit 0 # já existe outro rodando — sai em silêncio

# ---------------- funções ---------------------
notificar() { # $1 título | $2 corpo | $3 ícone | $4 urgência (opcional)
  command -v notify-send >/dev/null 2>&1 || return 0
  notify-send -u "${4:-normal}" -i "$3" "$1" "$2" 2>/dev/null || true
}

tocar_som() {
  [[ -f "$AUDIO" ]] || return 0
  if command -v paplay >/dev/null 2>&1; then
    paplay "$AUDIO" >/dev/null 2>&1 & # leve; vem no pulseaudio-utils
  elif command -v mpv >/dev/null 2>&1; then
    mpv --no-video "$AUDIO" >/dev/null 2>&1 &
  fi
}

medir() { # imprime a latência; retorna 0 se algum host respondeu
  local host saida
  for host in "${HOSTS[@]}"; do
    if saida=$(LC_ALL=C ping -c 1 -W 2 "$host" 2>/dev/null); then
      awk -F'time=' '/time=/{split($2, a, " "); print a[1]; exit}' <<<"$saida"
      return 0
    fi
  done
  return 1
}

# ---------------- estado inicial --------------
estado_atual="online" # "online" = NÃO avisa se já começar bem; use "" p/ avisar
estado_avisado="online"
cnt_off=0
cnt_lento=0

# ---------------- loop principal --------------
while true; do
  latencia=$(medir)
  respondeu=$?
  [[ -n "$latencia" ]] || latencia="---"

  # classifica ESTA checagem (candidato — ainda sem confirmar)
  if ((respondeu != 0)); then
    candidato="offline"
  elif [[ "$latencia" =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    if awk -v l="$latencia" -v lim="$LIMITE" 'BEGIN{exit !(l < lim)}'; then
      candidato="online"
    else
      candidato="lento"
    fi
  else
    candidato="lento" # respondeu, mas a latência veio estranha
  fi

  # histerese: piorar exige confirmação; melhorar é imediato
  case "$candidato" in
  online)
    cnt_off=0
    cnt_lento=0
    estado_atual="online"
    ;;
  lento)
    cnt_off=0
    ((++cnt_lento >= FALHAS_LENTO)) && estado_atual="lento"
    ;;
  offline)
    cnt_lento=0
    ((++cnt_off >= FALHAS_OFF)) && estado_atual="offline"
    ;;
  esac

  # avisa só na transição
  if [[ "$estado_atual" != "$estado_avisado" ]]; then
    case "$estado_atual" in
    online)
      notificar "🟢 ONLINE" "Ping: ${latencia} ms" "$ICON_DIR/online.gif"
      tocar_som
      ;;
    lento)
      notificar "🟡 INTERNET LENTA" "Ping: ${latencia} ms" "$ICON_DIR/ok.png"
      ;;
    offline)
      notificar "🔴 OFFLINE" "Sem resposta do servidor." "$ICON_DIR/offline.png" critical
      ;;
    esac
    estado_avisado="$estado_atual"
  fi

  sleep "$INTERVALO"
done
