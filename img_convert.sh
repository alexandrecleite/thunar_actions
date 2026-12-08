#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com
# 09/11/2026
# Converte uma ou mais imagens para outro formato.
# Uso: img_convert.sh [-f formato] arquivo [arquivo ...]
#   sem -f: pergunta o formato com o zenity
#   com -f: roda direto na linha de comando (ex.: img_convert.sh -f webp *.png)
# Thunar: img_convert.sh %F

FORMATOS=(png jpg webp bmp gif jxl)

# ImageMagick 7 usa "magick"; o "convert" fica de reserva
IM=(convert)
command -v magick >/dev/null && IM=(magick)

# O ImageMagick desta máquina lê/grava JXL?
IM_JXL=
"${IM[@]}" -list format 2>/dev/null | grep -qE '^ *JXL' && IM_JXL=1

# extensão em minúsculas, com jpeg tratado como jpg
ext() { local e="${1##*.}"; e="${e,,}"; echo "${e/jpeg/jpg}"; }

# Converte $1 em $2. Para JXL usa o ImageMagick se ele tiver suporte;
# senão usa cjxl/djxl (libjxl-tools), passando por um png temporário
conv() {
    local in="$1" out="$2" ei eo tmp rc
    ei=$(ext "$in"); eo=$(ext "$out")

    if [ -n "$IM_JXL" ] || { [ "$ei" != jxl ] && [ "$eo" != jxl ]; }; then
        "${IM[@]}" "$in" "$out"
        return
    fi

    if [ "$ei" = jxl ]; then
        tmp=$(mktemp --suffix=.png) || return 1
        djxl "$in" "$tmp" >/dev/null 2>&1 && "${IM[@]}" "$tmp" "$out"
        rc=$?
        rm -f "$tmp"
        return $rc
    fi

    # destino jxl: png/jpg/gif o cjxl lê direto (jpg vira recompressão sem perdas)
    case $ei in
        png|jpg|gif) cjxl "$in" "$out" >/dev/null 2>&1 ;;
        *)
            tmp=$(mktemp --suffix=.png) || return 1
            "${IM[@]}" "$in" "$tmp" && cjxl "$tmp" "$out" >/dev/null 2>&1
            rc=$?
            rm -f "$tmp"
            return $rc
            ;;
    esac
}

while getopts "f:" op; do
    case $op in
        f) FORMATO=$(ext "x.$OPTARG") ;;
        *) exit 1 ;;
    esac
done
shift $((OPTIND-1))

cli=${FORMATO:+1}

erro() {
    if [ -n "$cli" ]; then
        echo "$1" >&2
    else
        zenity --error --no-markup --title="Converter Imagem" --text="$1"
    fi
    exit 1
}

if [ $# -eq 0 ]; then
    echo "Uso: ${0##*/} [-f formato] arquivo [arquivo ...]" >&2
    exit 1
fi

# Sem -f: pergunta o formato (some da lista o formato, se todos os arquivos já o tiverem)
if [ -z "$FORMATO" ]; then
    exts=$(for f in "$@"; do ext "$f"; done | sort -u)
    lista=()
    for f in "${FORMATOS[@]}"; do
        [ "$f" != "$exts" ] && lista+=("${f^^}")
    done

    [ $# -eq 1 ] && alvo=$(basename "$1") || alvo="$# arquivos"

    FORMATO=$(zenity --list --title="Converter Imagem" \
        --text="Escolha o formato de destino para:\n$alvo" \
        --column="Formatos Disponíveis" \
        "${lista[@]}" --width=300 --height=360)

    # Cancelou ou fechou a janela
    [ -z "$FORMATO" ] && exit 0
    FORMATO="${FORMATO,,}"
fi

if [[ " ${FORMATOS[*]} " != *" $FORMATO "* ]]; then
    echo "Formato inválido: $FORMATO (use: ${FORMATOS[*]})" >&2
    exit 1
fi

# JXL sem suporte no ImageMagick: precisa do cjxl/djxl
if [ -z "$IM_JXL" ]; then
    usa_jxl=
    [ "$FORMATO" = jxl ] && usa_jxl=1
    for f in "$@"; do [ "$(ext "$f")" = jxl ] && usa_jxl=1; done
    if [ -n "$usa_jxl" ] && ! { command -v cjxl && command -v djxl; } >/dev/null; then
        erro "Sem suporte a JXL. Instale o libjxl-tools:
sudo apt install libjxl-tools"
    fi
fi

ok=0
erros=()

for arq in "$@"; do
    nome=$(basename "$arq")
    novo="${arq%.*}.$FORMATO"

    if [ ! -f "$arq" ]; then
        erros+=("$nome (não encontrado)")
    elif [ "$(ext "$arq")" = "$FORMATO" ]; then
        erros+=("$nome (já está em $FORMATO)")
    elif [ -e "$novo" ]; then
        erros+=("$nome (já existe ${novo##*/})")
    elif conv "$arq" "$novo" 2>/dev/null; then
        ok=$((ok+1))
    else
        rm -f "$novo"
        erros+=("$nome (erro na conversão)")
    fi
done

msg="Convertidos para ${FORMATO^^}: $ok"
[ ${#erros[@]} -gt 0 ] && msg+=$'\n\nNão convertidos:\n'$(printf '%s\n' "${erros[@]}")

if [ -n "$cli" ]; then
    echo "$msg"
elif [ ${#erros[@]} -gt 0 ]; then
    zenity --warning --no-markup --title="Converter Imagem" --text="$msg"
else
    zenity --notification --text="Sucesso! $msg"
fi

[ ${#erros[@]} -eq 0 ]
