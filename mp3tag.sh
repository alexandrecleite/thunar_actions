#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com - (Com aquela ajuda do Claude)
# Script para adicionar ou atualizar tags mp3

# mp3tag.sh - preenche tags de mp3 usando MusicBrainz + AcoustID (opcional)
#          e, como último recurso, a busca do iTunes
# Uso: mp3tag.sh [-o at|ta] [-n] arquivo.mp3 [...]
#   -o at = "Artista - Título" (padrão)   -o ta = "Título - Artista"
#   -n    = se tudo falhar, grava só artista/título tirados do nome do arquivo
UA="mp3tag/1.0 (script pessoal)"
ACOUSTID_KEY="rxdNcrBKta"

# Filtro jq: entre as gravações com boa pontuação, prefere as confirmadas
# pelo áudio ($ids) e, depois, a do álbum oficial mais antigo.
JQ='
def melhor:
  (.releases // []) as $rs
  | (([ $rs[] | select(.status == "Official"
        and (.["release-group"]["primary-type"] == "Album")
        and ((.["release-group"]["secondary-types"] // []) | length == 0)) ]
      | sort_by(.date // "9999") | .[0]) // $rs[0] // {}) as $r
  | { t: .title, a: .["artist-credit"][0].name, al: ($r.title // ""),
      d: (($r.date // "")[0:4]), n: ($r.media[0].track[0].number // ""),
      k: ($r.date // "9999"), v: ((.id as $i | $ids | index($i)) != null) };
[ .recordings[] | select(.score >= 85) | melhor ]
| sort_by([(if .v then 0 else 1 end), .k]) | .[0] // empty
| [ .t, .a, .al, .d, .n, (if .v then "1" else "0" end) ] | join("|")
'

# Python: escolhe o resultado do iTunes cujo artista/título batem com o nome
IFS= read -r -d '' PY_ITUNES <<'PY' || true
import sys, json, re, unicodedata
def norm(s):
    s = unicodedata.normalize("NFKD", s)
    s = "".join(c for c in s if not unicodedata.combining(c)).lower()
    return " ".join(re.sub(r"[^a-z0-9]+", " ", s).split())
def has(big, small):
    return bool(small) and (" " + small + " ") in (" " + big + " ")
artist, title = norm(sys.argv[1]), norm(sys.argv[2])
try:
    res = json.load(sys.stdin).get("results", [])
except Exception:
    sys.exit(0)
for r in res:
    ta, tt = norm(r.get("artistName", "")), norm(r.get("trackName", ""))
    if artist:
        ok = has(tt, title) and (has(ta, artist) or has(artist, ta))
    else:
        ok = (tt == title)
    if ok:
        print("|".join([r.get("trackName", ""), r.get("artistName", ""),
                        r.get("collectionName", ""),
                        (r.get("releaseDate", "") or "")[:4],
                        str(r.get("trackNumber", "") or "")]))
        break
PY

erro() { zenity --error --no-markup --title="mp3tag by ACL" --text="$1" --width=400; exit 1; }

# busca "<query>" [limite]  -> usa $ids (JSON) definido no loop
# Repete até 3 vezes se o MusicBrainz responder com erro (limite/503).
# Se todas falharem, marca $ERRFILE para a mensagem de falha ser específica.
busca() {
    local q="$1" n out cod
    for n in 1 2 3; do
        out=$(curl -s -m 15 -A "$UA" -G "https://musicbrainz.org/ws/2/recording/" \
            --data-urlencode "query=$q" --data-urlencode "fmt=json" \
            --data-urlencode "limit=${2:-5}" -w '\n%{http_code}')
        cod="${out##*$'\n'}"; out="${out%$'\n'*}"
        if [ "$cod" = "200" ]; then
            jq -r --argjson ids "$ids" "$JQ" <<<"$out" 2>/dev/null
            return
        fi
        sleep $((n * 2))
    done
    echo 1 > "$ERRFILE"
}

# itunes "<artista>" "<título>" -> resultado em $RES_IT ("t|a|al|ano|faixa")
# (não chamar dentro de $(...), para o controle de tempo funcionar)
itunes() {
    RES_IT=""
    [ -z "$1$2" ] && return
    command -v python3 >/dev/null || return
    local espera=$(( 3 - ($(date +%s) - ${T_ITUNES:-0}) ))
    [ "$espera" -gt 0 ] && sleep "$espera"
    T_ITUNES=$(date +%s)
    RES_IT=$(curl -s -m 15 -A "$UA" -G "https://itunes.apple.com/search" \
        --data-urlencode "term=$1 $2" --data-urlencode "entity=song" \
        --data-urlencode "limit=15" \
      | python3 -c "$PY_ITUNES" "$1" "$2" 2>/dev/null)
}

# tentar "<rótulo>" "<query>" -> só roda se ainda não achou e a query não é vazia
tentar() {
    [ -n "$campos" ] && return
    [ -z "$2" ] && return
    [ -n "$tentou" ] && sleep 1
    tentou=1
    campos=$(busca "$2")
    if [ -n "$campos" ]; then
        aprox="$1"
        [[ "$campos" == *"|1" ]] && status="confirmado pelo áudio"
    fi
}

# prefixos "<nome>" -> "Ab* AND Cd*" (para busca aproximada de artista)
prefixos() {
    echo "$1" | sed 's/[^[:alnum:]]\+/ /g' | xargs -n1 2>/dev/null | sed 's/$/*/' | paste -sd' ' | sed 's/ / AND /g'
}

# acoustid <arquivo> -> array JSON de MBIDs de gravações reconhecidas pelo áudio
acoustid() {
    if [ -z "$ACOUSTID_KEY" ] || ! command -v fpcalc >/dev/null; then echo '[]'; return; fi
    local j dur fp
    j=$(fpcalc -json "$1" 2>/dev/null) || { echo '[]'; return; }
    dur=$(jq -r '.duration | floor' <<<"$j" 2>/dev/null)
    fp=$(jq -r '.fingerprint' <<<"$j" 2>/dev/null)
    [ -z "$fp" ] || [ "$fp" = "null" ] && { echo '[]'; return; }
    curl -s -m 20 -A "$UA" "https://api.acoustid.org/v2/lookup" \
        -d "client=$ACOUSTID_KEY" -d "meta=recordings" -d "duration=$dur" \
        --data-urlencode "fingerprint=$fp" \
      | jq -c '[ .results[]? | select(.score >= 0.8) | .recordings[]?.id ] | unique | .[:10]' 2>/dev/null \
      || echo '[]'
}

# atualiza o texto da janela de progresso
msg() { echo "# $1" >&"${PROG[1]}" 2>/dev/null; }

ordem=""; so_nome=""
while getopts "o:n" op; do
    case $op in o) ordem="$OPTARG" ;; n) so_nome=1 ;; *) exit 1 ;; esac
done
shift $((OPTIND-1))

for dep in curl jq mid3v2 zenity; do
    command -v "$dep" >/dev/null || erro "Programa não encontrado: $dep"
done
[ $# -eq 0 ] && erro "Uso: mp3tag.sh [-o at|ta] [-n] arquivo.mp3 [outros.mp3 ...]"

ordem="${ordem:-at}"
[[ "$ordem" =~ ^(at|ta)$ ]] || erro "Ordem inválida: use -o at ou -o ta"

ERRFILE=$(mktemp)

# janela de progresso (pulsante, sem botão de cancelar)
coproc PROG { exec zenity --progress --pulsate --no-cancel \
    --title="mp3tag by ACL" --text="Iniciando..." --width=450; }
trap 'kill "$PROG_PID" 2>/dev/null; rm -f "$ERRFILE"' EXIT

ok=""; falhas=""; i=0

for f in "$@"; do
    i=$((i+1))
    nome=$(basename "$f")
    msg "[$i/$#] ${nome//[&<>]/ }"
    : > "$ERRFILE"
    [ -f "$f" ] || { falhas+="$nome: arquivo não encontrado\n"; continue; }

    # --- limpa o nome: tira nº da faixa e (parênteses)/[colchetes],
    #     normaliza o separador ("- ", " -", –, —) para " - " ---
    base0=$(echo "${nome%.*}" | sed -E '
        s/^[0-9]+[. _-]*//
        s/ *\([^)]*\)//g
        s/ *\[[^]]*\]//g
        s/ +[-–—] +| +[-–—]|[-–—] +/ - /
        s/  +/ /g
        s/^ +| +$//g')

    # variante sem número final ("nome 1", "nome_1"): só usada se a 1ª falhar
    base_sn=$(echo "$base0" | sed -E 's/[ _-]+[0-9]{1,3}$//')
    variantes=("$base0")
    [ -n "$base_sn" ] && [ "$base_sn" != "$base0" ] && variantes+=("$base_sn")

    # impressão digital do áudio (uma vez por arquivo)
    ids=$(acoustid "$f"); [ -z "$ids" ] && ids='[]'
    status="não verificado pelo áudio"
    campos=""; aprox=""; tentou=""; audio_feito=""; nv=0; tent_it=""

    for base in "${variantes[@]}"; do
        nv=$((nv+1))

        # --- artista / título (ou só o título) ---
        artist=""; title=""
        if [[ "$base" == *" - "* ]]; then
            p1="${base%% - *}"; p2="${base#* - }"
            if [ "$ordem" = "at" ]; then artist="$p1"; title="$p2"
            else artist="$p2"; title="$p1"; fi
        else
            artist=$(mid3v2 -l "$f" 2>/dev/null | sed -n 's/^TPE1=//p' | head -1)
            title=$(mid3v2 -l "$f" 2>/dev/null | sed -n 's/^TIT2=//p' | head -1)
            [ -z "$title" ] && title="$base"      # nome sem separador = só o título
        fi
        artist="${artist//\"/}"; title="${title//\"/}"

        # título simplificado: corta complementos após " + ", " / ", ft., feat.
        title_curto=$(echo "$title" | sed -E 's# +(\+|/|ft\.?|feat\.?|featuring) .*$##I; s/ +$//')

        # --- queries possíveis ---
        q_exato=""; q_aprox=""; q_inv=""; q_inv_aprox=""; q_tit=""
        q_curto=""; q_curto_aprox=""
        if [ -n "$artist" ] && [ -n "$title" ]; then
            q_exato="artist:\"$artist\" AND recording:\"$title\""
            q_inv="artist:\"$title\" AND recording:\"$artist\""
            pref=$(prefixos "$artist")
            [ -n "$pref" ] && q_aprox="recording:\"$title\" AND artist:($pref)"
            pref_inv=$(prefixos "$title")
            [ -n "$pref_inv" ] && q_inv_aprox="recording:\"$artist\" AND artist:($pref_inv)"
            if [ -n "$title_curto" ] && [ "$title_curto" != "$title" ]; then
                q_curto="artist:\"$artist\" AND recording:\"$title_curto\""
                [ -n "$pref" ] && q_curto_aprox="recording:\"$title_curto\" AND artist:($pref)"
            fi
        elif [ -n "$title" ]; then
            q_tit="recording:\"$title\""          # só título: só quando não há artista
        fi

        # 1) nome exato  2) artista aproximado  3) título simplificado
        tentar "" "$q_exato"
        tentar " (busca aproximada)" "$q_aprox"
        tentar " (título simplificado)" "$q_curto"
        tentar " (título simplificado, busca aproximada)" "$q_curto_aprox"

        # 4) áudio: confirma o resultado ou identifica pelo som (uma vez só)
        if [ "$ids" != "[]" ] && [ -z "$audio_feito" ]; then
            audio_feito=1
            if [[ "$campos" == *"|1" ]]; then
                status="confirmado pelo áudio"
            else
                [ -n "$tentou" ] && sleep 1
                tentou=1
                q=$(jq -r '"rid:(" + join(" OR ") + ")"' <<<"$ids")
                c2=$(busca "$q" 10)
                if [ -n "$c2" ]; then
                    campos="$c2"; aprox=""
                    status="identificado pelo áudio (nome do arquivo divergia)"
                else
                    status="não confirmado pelo áudio"
                fi
            fi
        fi

        # 5) ordem invertida (exata e aproximada)  6) só o título (se não há artista)
        tentar " (ordem invertida)" "$q_inv"
        tentar " (ordem invertida, busca aproximada)" "$q_inv_aprox"
        tentar " (só pelo título — confira)" "$q_tit"

        [ -n "$campos" ] && break
    done

    # achou só depois de tirar o número final
    [ -n "$campos" ] && [ "$nv" -gt 1 ] && [ -n "$aprox$status" ] && \
        [[ "$status" != identificado* ]] && aprox+=" (sem número final)"

    # 7) último recurso: iTunes (só se o MusicBrainz não deu erro de conexão)
    if [ -z "$campos" ] && [ ! -s "$ERRFILE" ]; then
        tent_it=1
        itunes "$artist" "$title"
        [ -z "$RES_IT" ] && [ -n "$title_curto" ] && [ "$title_curto" != "$title" ] \
            && itunes "$artist" "$title_curto"
        [ -z "$RES_IT" ] && [ -n "$artist" ] && [ -n "$title" ] \
            && itunes "$title" "$artist"
        if [ -n "$RES_IT" ]; then
            campos="$RES_IT|0"
            aprox=" (fonte: iTunes — confira)"
        fi
    fi

    # 8) opção -n: grava só artista/título do nome do arquivo (com parênteses)
    if [ -z "$campos" ] && [ -n "$so_nome" ] && [ ! -s "$ERRFILE" ]; then
        base_raw=$(echo "${nome%.*}" | sed -E '
            s/^[0-9]+[. _-]*//
            s/ +[-–—] +| +[-–—]|[-–—] +/ - /
            s/  +/ /g
            s/^ +| +$//g')
        art_n=""; tit_n="$base_raw"
        if [[ "$base_raw" == *" - "* ]]; then
            p1="${base_raw%% - *}"; p2="${base_raw#* - }"
            if [ "$ordem" = "at" ]; then art_n="$p1"; tit_n="$p2"
            else art_n="$p2"; tit_n="$p1"; fi
        fi
        if [ -n "$tit_n" ]; then
            campos="$tit_n|$art_n||||0"
            aprox=" (só pelo nome do arquivo)"
            status="sem verificação — tags tiradas do nome do arquivo"
        fi
    fi

    if [ -z "$campos" ]; then
        if [ -s "$ERRFILE" ]; then
            falhas+="$nome: falha de conexão ou limite do MusicBrainz (rode de novo mais tarde)\n"
        else
            if [ -n "$artist" ]; then alvo="$artist - $title"; else alvo="$title"; fi
            tent="nome exato, aproximado"
            [ -n "$q_curto" ] && tent+=", título simplificado"
            [ -n "$q_inv" ] && tent+=", ordem invertida"
            [ -n "$q_tit" ] && tent+=", só título"
            [ "$nv" -gt 1 ] && tent+=", sem número final"
            [ -n "$tent_it" ] && tent+=", iTunes"
            [ "$ids" = "[]" ] && tent+="; o áudio não foi identificado (confira fpcalc e a chave)"
            falhas+="$nome: nada encontrado para \"$alvo\" (tentei: $tent)\n"
        fi
        sleep 1; continue
    fi

    IFS='|' read -r t a al ano faixa _ <<< "$campos"
    args=()
    [ -n "$t" ] && args+=(-t "$t")
    [ -n "$a" ] && args+=(-a "$a")
    [ -n "$al" ] && args+=(-A "$al")
    [ -n "$ano" ] && args+=(-y "$ano")
    [[ "$faixa" =~ ^[0-9]+$ ]] && args+=(-T "$faixa")

    if [ ${#args[@]} -gt 0 ] && mid3v2 "${args[@]}" "$f" 2>/dev/null; then
        ok+="$nome$aprox\n  Verificação: $status\n  Título: $t\n  Artista: ${a:--}\n  Álbum: ${al:--}\n  Ano: ${ano:--}\n  Faixa: ${faixa:--}\n\n"
    else
        falhas+="$nome: erro ao gravar as tags\n"
    fi
    sleep 1
done

# fecha a janela de progresso antes de mostrar os resultados
kill "$PROG_PID" 2>/dev/null; wait "$PROG_PID" 2>/dev/null

[ -n "$ok" ] && printf '%b' "$ok" | zenity --text-info --title="Tags adicionadas" --width=700 --height=500
[ -n "$falhas" ] && printf '%b' "$falhas" | sed G | zenity --text-info --title="Falhas" --width=700 --height=500
[ -z "$falhas" ]