#!/usr/bin/env bash
# by Claude a pedido de Alexandre C. Leite - pu2tki@gmail.com
# 26/10/2026
# vt_scan.sh - Verifica arquivos no VirusTotal (Custom Action do Thunar)
# Dependências: curl jq zenity coreutils xdg-utils
# Uso: vt_scan.sh arquivo1 [arquivo2 ...]

set -u

CONF_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/virustotal"
KEY_FILE="$CONF_DIR/api_key"
API="https://www.virustotal.com/api/v3"
LIMITE_SIMPLES=$((32 * 1024 * 1024))   # acima disso usa upload_url
LIMITE_MAXIMO=$((650 * 1024 * 1024))   # limite do VirusTotal
TITULO="VirusTotal"

erro() { zenity --error --title="$TITULO" --text="$1" --width=400; }

# --- dependências ---
faltando=()
for c in curl jq zenity sha256sum xdg-open; do
    command -v "$c" >/dev/null || faltando+=("$c")
done
if ((${#faltando[@]})); then
    erro "Dependências ausentes: ${faltando[*]}\n\nInstale com:\nsudo apt install curl jq zenity xdg-utils"
    exit 1
fi

[[ $# -eq 0 ]] && { erro "Nenhum arquivo selecionado."; exit 1; }

# --- chave da API ---
if [[ ! -s "$KEY_FILE" ]]; then
    chave=$(zenity --entry --hide-text --title="$TITULO" --width=450 \
        --text="Cole sua API key do VirusTotal\n(virustotal.com → perfil → API Key):") || exit 1
    [[ -z "$chave" ]] && exit 1
    mkdir -p "$CONF_DIR"
    umask 077
    printf '%s\n' "$chave" > "$KEY_FILE"
    chmod 600 "$KEY_FILE"
fi
KEY=$(tr -d '[:space:]' < "$KEY_FILE")

# --- progresso (janela pulsante) ---
exec 3> >(zenity --progress --pulsate --no-cancel --auto-close \
    --title="$TITULO" --text="Iniciando..." --width=400 2>/dev/null)
PROG_PID=$!
status() { echo "# $1" >&3; }
fim_progresso() { exec 3>&-; }
trap fim_progresso EXIT

# --- chamada à API com tratamento do limite (free: 4 req/min) ---
HTTP_CODE=""; BODY=""
api() {
    local url="$1"; shift
    local out
    while :; do
        out=$(curl -sS -w '\n%{http_code}' -H "x-apikey: $KEY" "$url" "$@" 2>&1) || {
            HTTP_CODE=000; BODY="$out"; return 1; }
        HTTP_CODE=${out##*$'\n'}
        BODY=${out%$'\n'*}
        if [[ $HTTP_CODE == 429 ]]; then
            status "Limite da API atingido, aguardando 60s..."
            sleep 60
            continue
        fi
        return 0
    done
}

resumo_stats() {
    jq -r '"\(.malicious) malicioso(s), \(.suspicious) suspeito(s) — \([.[]]|add) mecanismos"'
}

RELATORIO=""
URLS=()

for arquivo in "$@"; do
    nome=$(basename -- "$arquivo")

    if [[ ! -f "$arquivo" ]]; then
        RELATORIO+="⚠ $nome: não é um arquivo (pastas são ignoradas)\n\n"
        continue
    fi

    tamanho=$(stat -c %s -- "$arquivo")
    if ((tamanho > LIMITE_MAXIMO)); then
        RELATORIO+="⚠ $nome: maior que 650 MB, não pode ser enviado\n\n"
        continue
    fi

    status "Calculando hash: $nome"
    sha=$(sha256sum -- "$arquivo" | cut -d' ' -f1)
    link="https://www.virustotal.com/gui/file/$sha"

    # 1) já existe no VirusTotal?
    status "Consultando: $nome"
    api "$API/files/$sha" || { RELATORIO+="❌ $nome: falha de rede\n\n"; continue; }

    if [[ $HTTP_CODE == 200 ]]; then
        stats=$(jq -c '.data.attributes.last_analysis_stats' <<<"$BODY" | resumo_stats)
        RELATORIO+="✔ $nome (já analisado)\n   $stats\n\n"
        URLS+=("$link")
        continue
    elif [[ $HTTP_CODE == 401 || $HTTP_CODE == 403 ]]; then
        fim_progresso
        erro "API key inválida ou sem permissão.\nApague $KEY_FILE para informar outra."
        exit 1
    elif [[ $HTTP_CODE != 404 ]]; then
        RELATORIO+="❌ $nome: erro HTTP $HTTP_CODE\n\n"
        continue
    fi

    # 2) desconhecido: confirmar upload
    if ! zenity --question --title="$TITULO" --width=450 \
        --text="<b>$nome</b> ainda não existe no VirusTotal.\n\nEnviar o arquivo? Ele ficará acessível a outros usuários do serviço (evite documentos privados)." \
        --ok-label="Enviar" --cancel-label="Pular" 2>/dev/null; then
        RELATORIO+="⏭ $nome: envio cancelado\n\n"
        continue
    fi

    status "Enviando: $nome"
    if ((tamanho > LIMITE_SIMPLES)); then
        api "$API/files/upload_url" || { RELATORIO+="❌ $nome: falha de rede\n\n"; continue; }
        up_url=$(jq -r '.data // empty' <<<"$BODY")
        [[ -z "$up_url" ]] && { RELATORIO+="❌ $nome: não obteve upload_url\n\n"; continue; }
    else
        up_url="$API/files"
    fi
    api "$up_url" -F "file=@$arquivo" || { RELATORIO+="❌ $nome: falha no upload\n\n"; continue; }
    if [[ $HTTP_CODE != 200 ]]; then
        RELATORIO+="❌ $nome: upload falhou (HTTP $HTTP_CODE)\n\n"
        continue
    fi
    id=$(jq -r '.data.id' <<<"$BODY")

    # 3) aguardar análise (até ~5 min)
    concluido=0
    for _ in $(seq 1 60); do
        status "Aguardando análise: $nome"
        sleep 5
        api "$API/analyses/$id" || continue
        [[ $HTTP_CODE == 200 ]] || continue
        if [[ $(jq -r '.data.attributes.status' <<<"$BODY") == completed ]]; then
            concluido=1
            break
        fi
    done

    if ((concluido)); then
        stats=$(jq -c '.data.attributes.stats' <<<"$BODY" | resumo_stats)
        RELATORIO+="✔ $nome (recém-analisado)\n   $stats\n\n"
    else
        RELATORIO+="⏳ $nome: análise ainda em andamento, veja no site\n\n"
    fi
    URLS+=("$link")
done

fim_progresso
wait "$PROG_PID" 2>/dev/null

# --- resultado ---
if ((${#URLS[@]})); then
    if zenity --question --title="$TITULO — Resultado" --width=500 \
        --text="$RELATORIO" --ok-label="Abrir no VirusTotal" --cancel-label="Fechar" 2>/dev/null; then
        for u in "${URLS[@]}"; do xdg-open "$u" >/dev/null 2>&1 & done
    fi
else
    zenity --info --title="$TITULO — Resultado" --width=500 --text="$RELATORIO" 2>/dev/null
fi