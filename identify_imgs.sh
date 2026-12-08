#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com 
# 27/09/2026 
#

{
    if [ "$#" -eq 0 ]; then
        echo "Nenhum arquivo foi informado."
        exit 1
    fi

    for arq in "$@"; do
        echo "========================================"
        echo "$arq"
        echo "========================================"

        if [ -e "$arq" ]; then
            if ! info=$(identify -format '%m %wx%h %[colorspace] %z-bit' "$arq" 2>/dev/null); then
                # ImageMagick sem suporte ao formato (ex.: JXL): usa o exiftool
                info=$(exiftool -f -p '${FileType} ${ImageWidth}x${ImageHeight}' "$arq" 2>&1)
            fi
            bytes=$(stat -c '%s' "$arq")
            tamanho=$(numfmt --to=iec --suffix=B "$bytes")
            descricao=$(exiftool -Description "$arq")

            echo "$info" | sed "s/$/ $tamanho/" ; echo $descricao
        else
            echo "ERRO: arquivo não encontrado: $arq"
        fi

        echo
    done

    echo "*** FINALIZADO ***"
} | zenity --text-info \
          --title="Identificação dos arquivos" \
          --width=900 \
          --height=500