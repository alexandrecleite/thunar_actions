#!/usr/bin/env bash
# by Claude + Alexandre C. Leite - pu2tki@gmail.com 
# 26/10/2026 
# Script para embutir legenda(s) em vídeo, sem recodificar
# Formatos: mp4, m4v, mov, mkv
# Uso no Thunar: /caminho/add_legenda.sh %F

for cmd in ffmpeg ffprobe zenity; do
    command -v "$cmd" >/dev/null || { echo "Falta o comando: $cmd" >&2; exit 1; }
done

# Detecta idioma pelo nome (ex.: filme.pt.srt, filme.en.srt); padrão: por
idioma_da_legenda() {
    local nome="${1##*/}"; nome="${nome%.*}"
    local tag="${nome##*.}"
    case "${tag,,}" in
        pt|pt-br|ptbr|por|br) echo "por" ;;
        en|eng)               echo "eng" ;;
        es|spa)               echo "spa" ;;
        fr|fra|fre)           echo "fra" ;;
        de|deu|ger)           echo "deu" ;;
        it|ita)               echo "ita" ;;
        *)                    echo "por" ;;
    esac
}

processar_video() {
    local video="$1"
    local dir nome base ext saida

    dir=$(dirname "$video")
    nome=$(basename "$video")
    base="${nome%.*}"
    ext="${nome##*.}"
    saida="$dir/${base}_Leg.${ext}"

    # Seletor de legendas (uma ou várias)
    local escolha
    escolha=$(zenity --file-selection --multiple --separator=$'\n' \
        --title="Escolha a(s) legenda(s) para: $nome" \
        --filename="$dir/" \
        --file-filter="Legendas | *.srt *.SRT *.vtt *.ass *.ssa") || return 0
    [ -z "$escolha" ] && return 0

    local legendas=()
    mapfile -t legendas <<< "$escolha"

    if [ -e "$saida" ]; then
        zenity --question --title="Legendar vídeo" \
            --text="O arquivo já existe:\n$(basename "$saida")\n\nSobrescrever?" || return 0
    fi

    # Quantas legendas o vídeo original já possui (para manter e ajustar índices)
    local existentes
    existentes=$(ffprobe -v error -select_streams s \
        -show_entries stream=index -of csv=p=0 "$video" 2>/dev/null | grep -c .)

    # Monta os argumentos do ffmpeg
    local args=(-nostdin -y -loglevel error -i "$video")
    local i leg idx
    for leg in "${legendas[@]}"; do
        args+=(-i "$leg")
    done

    # Vídeo, áudios e legendas já existentes do original
    args+=(-map 0:v -map 0:a? -map 0:s?)
    # Legendas novas (inputs 1, 2, 3...)
    for i in "${!legendas[@]}"; do
        args+=(-map "$((i + 1)):0")
    done

    args+=(-c copy)

    # Codec e idioma de cada legenda NOVA (índice de saída = existentes + i)
    for i in "${!legendas[@]}"; do
        idx=$((existentes + i))
        case "${ext,,}" in
            mkv)
                case "${legendas[$i],,}" in
                    *.ass|*.ssa) args+=(-c:s:"$idx" ass) ;;
                    *)           args+=(-c:s:"$idx" srt) ;;
                esac ;;
            *)
                args+=(-c:s:"$idx" mov_text) ;;
        esac
        args+=(-metadata:s:s:"$idx" language="$(idioma_da_legenda "${legendas[$i]}")")
    done

    args+=("$saida")

    local status_file
    status_file=$(mktemp)

    {
        ffmpeg "${args[@]}"
        echo $? > "$status_file"
    } | zenity --progress --pulsate --auto-close --no-cancel \
        --title="Processando..." \
        --text="Embutindo ${#legendas[@]} legenda(s) em $nome..."

    local status
    status=$(cat "$status_file")
    rm -f "$status_file"

    if [ "$status" = "0" ]; then
        zenity --info --title="FINALIZADO" --timeout=15 \
            --text="Arquivo Final:\n$(basename "$saida")"
    else
        rm -f "$saida"
        zenity --error --title="Legendar vídeo" \
            --text="Falha ao embutir a(s) legenda(s) em:\n$nome"
    fi
}

if [ $# -eq 0 ]; then
    zenity --error --title="Legendar vídeo" --text="Selecione um vídeo."
    exit 1
fi

for arquivo in "$@"; do
    case "${arquivo,,}" in
        *.mp4|*.m4v|*.mov|*.mkv) processar_video "$arquivo" ;;
        *) zenity --warning --title="Legendar vídeo" \
               --text="Formato não suportado:\n$(basename "$arquivo")" ;;
    esac
done
