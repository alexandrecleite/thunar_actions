#!/usr/bin/env bash
# by Claude a pedidos de Alexandre C. Leite - pu2tki@gmail.com
# md2txt.sh - converte arquivos Markdown em texto puro (.txt) usando pandoc
# Uso: md2txt.sh arquivo1.md [arquivo2.md ...]
# Thunar: md2txt.sh %F

if ! command -v pandoc >/dev/null 2>&1; then
    zenity --error --title="md2txt" --text="pandoc não encontrado.\nInstale com: sudo apt install pandoc" 2>/dev/null
    exit 1
fi

if [ $# -eq 0 ]; then
    zenity --error --title="md2txt" --text="Nenhum arquivo selecionado." 2>/dev/null
    exit 1
fi

convertidos=()
falhas=()

for arq in "$@"; do
    case "${arq,,}" in
        *.md|*.markdown) ;;
        *) falhas+=("$(basename "$arq") (não é .md)"); continue ;;
    esac

    base="${arq%.*}"
    saida="$base.txt"

    # não sobrescreve: gera nome_1.txt, nome_2.txt...
    n=1
    while [ -e "$saida" ]; do
        saida="${base}_$n.txt"
        n=$((n + 1))
    done

    if pandoc -f gfm -t plain --wrap=none -o "$saida" "$arq" 2>/dev/null; then
        convertidos+=("$saida")
    else
        rm -f "$saida"
        falhas+=("$(basename "$arq")")
    fi
done

# Aviso de falhas/ignorados
if [ ${#falhas[@]} -gt 0 ]; then
    zenity --warning --title="md2txt" \
        --text="Falharam/ignorados:\n$(printf '%s\n' "${falhas[@]}")" 2>/dev/null
fi

[ ${#convertidos[@]} -eq 0 ] && exit 0

# Menu: escolher quais arquivos convertidos visualizar
linhas=()
for f in "${convertidos[@]}"; do
    linhas+=(FALSE "$(basename "$f")" "$f")
done

mapfile -t escolhidos < <(
    zenity --list --checklist \
        --title="md2txt" \
        --text="Convertidos: ${#convertidos[@]}\n\nQuais deseja visualizar?" \
        --column="Ver" --column="Arquivo" --column="Caminho" \
        --hide-column=3 --print-column=3 --separator=$'\n' \
        --ok-label="Visualizar" --cancel-label="Fechar" \
        --width=500 --height=350 \
        "${linhas[@]}" 2>/dev/null
)

# Abre um por vez (só avança quando a janela é fechada)
total=${#escolhidos[@]}
i=0
for f in "${escolhidos[@]}"; do
    [ -f "$f" ] || continue
    i=$((i + 1))
    if [ "$i" -lt "$total" ]; then rotulo="Próximo"; else rotulo="Fechar"; fi

    zenity --text-info \
        --title="[$i/$total] $(basename "$f")" \
        --filename="$f" \
        --ok-label="$rotulo" --cancel-label="Parar" \
        --width=800 --height=600 2>/dev/null || break
done