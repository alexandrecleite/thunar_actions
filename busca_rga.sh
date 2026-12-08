#!/bin/bash
# por Alexandre C. Leite - pu2tki@gmail.com + Claude
# Script de custom action do thunar para busca de texto avançada.
# Pode ser utilizado em outros gerenciadores de arquivos também.

# 1. Seleção do tipo de busca
tipo=$(zenity --list --radiolist --title="Tipo de Busca" --column="Selecione" --column="Modo" TRUE "Normal" FALSE "Exclusão (Inverter Grep)")
[ -z "$tipo" ] && exit

# 2. Entrada do termo de busca
termo_original=$(zenity --entry --title="Termo de Busca" --text="Digite a palavra-chave:")
[ -z "$termo_original" ] && exit

# Substitui cada letra (com ou sem acento) por uma classe de caracteres do grep
termo_regex=$(echo "$termo_original" | tr '[:upper:]' '[:lower:]' | sed '
    s/[aáàâã]/\[aáàâã\]/g
    s/[eéèê]/\[eéèê\]/g
    s/[iíìî]/\[iíìî\]/g
    s/[oóòôõ]/\[oóòôõ\]/g
    s/[uúùû]/\[uúùû\]/g
    s/[cç]/\[cç\]/g
')

# Janela de progresso (pulsante) exibida durante a busca.
# Usa um FIFO para manter o zenity vivo sem processos extras e sem custo de CPU.
tmpdir=$(mktemp -d)
fifo="$tmpdir/pulse"
mkfifo "$fifo"
zenity --progress --pulsate --title="Buscando..." \
    --text="Procurando nos arquivos, aguarde..." --width=350 < "$fifo" &
zen_pid=$!
exec 3> "$fifo"

# Fecha a janela e limpa temporários ao sair (normal, cancelado ou com erro)
fechar_progresso() {
    exec 3>&-
    kill "$zen_pid" 2>/dev/null
    rm -rf "$tmpdir"
}
trap fechar_progresso EXIT

saida_total=""
total_arqs=0

# Filtra o texto vindo da entrada padrão conforme o modo escolhido
filtrar() {
    if [ "$tipo" = "Normal" ]; then
        grep -iEn --color=never "$termo_regex"
    else
        grep -ivEn --color=never "$termo_regex"
    fi
}

# Função interna para processar e buscar o termo em um arquivo individual
processar_arquivo() {
    local arquivo="$1"
    # Se a janela de progresso foi cancelada/fechada, aborta a busca
    kill -0 "$zen_pid" 2>/dev/null || exit
    local nome_arq=$(basename "$arquivo")
    local ext="${nome_arq##*.}"
    ext=$(echo "$ext" | tr "[:upper:]" "[:lower:]")
    local saida_arq=""

    case "$ext" in
        ods|odp)
            saida_arq=$(odt2txt "$arquivo" 2>/dev/null | filtrar)
            ;;
        xlsx)
            saida_arq=$(xlsx2csv "$arquivo" 2>/dev/null | filtrar)
            ;;
        xls)
            saida_arq=$(xls2csv "$arquivo" 2>/dev/null | filtrar)
            ;;
        ppt)
            saida_arq=$(catppt "$arquivo" 2>/dev/null | filtrar)
            ;;
        pptx)
            # pptx é um zip com XML: extrai texto dos slides e das anotações
            saida_arq=$(unzip -p "$arquivo" 'ppt/slides/slide*.xml' 'ppt/notesSlides/notesSlide*.xml' 2>/dev/null \
                | sed 's/<\/a:p>/\n/g; s/<[^>]*>//g; s/&lt;/</g; s/&gt;/>/g; s/&quot;/"/g; s/&apos;/'"'"'/g; s/&amp;/\&/g' \
                | grep -v '^[[:space:]]*$' | filtrar)
            ;;
        rar)
            saida_arq=$(unrar p -inul "$arquivo" 2>/dev/null | filtrar)
            ;;
        cdr)
            saida_arq=$(cdr2xhtml "$arquivo" 2>/dev/null \
                | sed -n '/<svg:text/,/<\/svg:text>/p' \
                | sed 's/<[^>]*>//g' \
                | grep -v '^[[:space:]]*$' | filtrar)
            ;;
        tdraw)
            # JSON gzipado (versões antigas: texto puro): busca nos textos dos objetos,
            # no título e nos metadados (assunto, palavras-chave, notas...)
            saida_arq=$(zcat -f -- "$arquivo" 2>/dev/null \
                | jq -r '(.title // empty, (.metadata // {} | .author, .subject, .keywords, .copyright, .notes), (.. | .spans? // empty | .[].text))
                         | strings | select(length > 0)' 2>/dev/null | filtrar)
            ;;
        ai)
            # .ai moderno é um PDF por dentro
            saida_arq=$(pdftotext "$arquivo" - 2>/dev/null | filtrar)
            ;;
        *)
            if [ "$tipo" = "Normal" ]; then
                saida_arq=$(rga -i --line-number --color=never "$termo_regex" "$arquivo" 2>/dev/null)
            else
                saida_arq=$(rga -i --line-number -v --color=never "$termo_regex" "$arquivo" 2>/dev/null)
            fi
            ;;
    esac

    # Se encontrar algo, acumula o resultado na variável global e conta o arquivo
    if [ -n "$saida_arq" ]; then
        saida_total="${saida_total}--- Resultados em: $nome_arq ---"$'\n'"$saida_arq"$'\n\n'
        total_arqs=$((total_arqs + 1))
    fi
}

# 3. Loop pelos argumentos passados pelo Thunar (%F)
for item in "$@"; do
    if [ -d "$item" ]; then
        while IFS= read -r arquivo_interno; do
            processar_arquivo "$arquivo_interno"
        done < <(find "$item" -type f 2>/dev/null)
    elif [ -f "$item" ]; then
        processar_arquivo "$item"
    fi
done

# 4. Exibição do resultado final
fechar_progresso
trap - EXIT
if [ -z "$saida_total" ]; then
    zenity --info --title="Busca Finalizada" --text="A busca terminou, mas o termo não foi encontrado." --width=350
else
    saida_total="${saida_total}-----------------------------------------------------"$'\n'"      *** BUSCA FINALIZADA ***"$'\n'"  Total de arquivos encontrados: $total_arqs "$'\n'"-----------------------------------------------------"
    printf '%s\n' "$saida_total" | iconv -f UTF-8 -t UTF-8 -c | zenity --text-info --title="Resultados da Busca" --width=800 --height=600
fi
