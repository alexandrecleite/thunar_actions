#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com
# 09/11/2026
# Extrai o texto de imagens ou PDFs com o indra-ocr (Thunar ou linha de comando).
# Thunar:   extrair_texto_imagem.sh %F   -> 1 formulário de opções, vale para todos os arquivos
# Terminal: extrair_texto_imagem.sh arquivo [arquivo2 ...]   -> texto puro no stdout
#           extrair_texto_imagem.sh arquivo [...] [opções do indra-ocr]
#           ex.: extrair_texto_imagem.sh doc.pdf --format md --math --dpi 300

# Na linha de comando (terminal) o erro vai para o stderr; no Thunar, para o zenity
erro() {
    if [ -t 1 ]; then
        echo "Erro: $1" >&2
    else
        zenity --error --no-markup --text="Erro: $1" --width=400
    fi
    exit 1
}

# O Thunar nem sempre tem o ~/.local/bin no PATH: usa o caminho completo como alternativa
INDRA=$(command -v indra-ocr || echo "$HOME/.local/bin/indra-ocr")
[ -x "$INDRA" ] || erro "o programa 'indra-ocr' não foi encontrado (pipx install indra-ocr)."

# Os arquivos vêm primeiro; o que começa com "-" em diante são opções do indra-ocr
arquivos=()
while [ $# -gt 0 ] && [[ "$1" != -* ]]; do arquivos+=("$1"); shift; done
[ ${#arquivos[@]} -gt 0 ] || erro "nenhum arquivo informado."
for a in "${arquivos[@]}"; do
    [ -f "$a" ] || erro "arquivo não encontrado: $a"
done
total=${#arquivos[@]}

opts=("$@"); saida=""; tempos=""; fmt="text"; pid=""

if [ ${#opts[@]} -gt 0 ]; then
    :                                    # opções passadas direto ao indra-ocr
elif [ -t 1 ]; then
    opts=(--format text)
else
    # Formulário com as opções do indra-ocr (campo vazio = padrão do programa)
    if [ "$total" -gt 1 ]; then alvo="$total arquivos"; else alvo=$(basename "${arquivos[0]}"); fi
    res=$(zenity --forms --title="Extrator de Texto" --text="Opções para: $alvo" \
        --ok-label="Extrair" --width=500 --separator=$'\n' \
        --add-combo="Formato de saída (--format)" --combo-values="text|md|json" \
        --add-combo="Modo (--mode)" --combo-values="auto|ocr|text" \
        --add-combo="Fórmulas matemáticas (--math)" --combo-values="Não|Sim" \
        --add-combo="Manter cabeçalho/rodapé (--keep-furniture)" --combo-values="Não|Sim" \
        --add-combo="OCR dentro de imagens (--no-image-ocr)" --combo-values="Sim|Não" \
        --add-combo="Mostrar tempos (--timings)" --combo-values="Não|Sim" \
        --add-entry="DPI do PDF (--dpi)" \
        --add-entry="Máximo de páginas (--max-pages)" \
        --add-entry="Núcleos de CPU (--cores)" \
        --add-password="Senha do PDF (--password)" \
        --add-entry="Pasta dos modelos (--model-dir)" \
        --add-entry="Salvar em pasta (--out)") || exit 0
    mapfile -t c <<<"$res"

    for n in 6 7 8; do
        [[ -z "${c[n]}" || "${c[n]}" =~ ^[0-9]+$ ]] || erro "DPI, páginas e núcleos devem ser números."
    done

    fmt="${c[0]:-text}"
    opts=(--format "$fmt")
    [ -n "${c[1]}" ]         && opts+=(--mode "${c[1]}")
    [ "${c[2]}" = "Sim" ]    && opts+=(--math)
    [ "${c[3]}" = "Sim" ]    && opts+=(--keep-furniture)
    [ "${c[4]}" = "Não" ]    && opts+=(--no-image-ocr)
    [ "${c[5]}" = "Sim" ]    && opts+=(--timings) && tempos=1
    [ -n "${c[6]}" ]         && opts+=(--dpi "${c[6]}")
    [ -n "${c[7]}" ]         && opts+=(--max-pages "${c[7]}")
    [ -n "${c[8]}" ]         && opts+=(--cores "${c[8]}")
    [ -n "${c[9]}" ]         && opts+=(--password "${c[9]}")
    [ -n "${c[10]}" ]        && opts+=(--model-dir "${c[10]}")
    if [ -n "${c[11]}" ]; then
        saida="${c[11]}"
        mkdir -p "$saida" || erro "não foi possível criar a pasta $saida"
        opts+=(--out "$saida")
    fi
fi

tmp=$(mktemp -d)
trap 'pkill -P "$pid" 2>/dev/null; kill "$pid" 2>/dev/null; rm -rf "$tmp"' EXIT

# Processa todos os arquivos, um depois do outro, com as mesmas opções
processar() {
    local n=0 a nome
    for a in "${arquivos[@]}"; do
        n=$((n+1)); nome=$(basename "$a")
        echo "[$n/$total] $nome" > "$tmp/estado"
        [ "$total" -gt 1 ] && printf '=== %s ===\n' "$nome"
        # O idioma é detectado automaticamente, não existe opção -l
        "$INDRA" "$a" "${opts[@]}" 2>"$tmp/err1" || echo "$nome: $(head -n1 "$tmp/err1")" >> "$tmp/falhas"
        cat "$tmp/err1" >> "$tmp/err"
        [ "$total" -gt 1 ] && echo
    done
}

processar > "$tmp/out" &
pid=$!

# Barra de progresso pulsante (só no zenity); cancelar encerra tudo
if [ ! -t 1 ]; then
    while kill -0 "$pid" 2>/dev/null; do
        echo "# $(cat "$tmp/estado" 2>/dev/null)"
        sleep 1
    done | zenity --progress --pulsate --auto-close --title="Extraindo texto..." --text="Processando, aguarde..." --width=350
    [ "${PIPESTATUS[1]}" -eq 0 ] || exit 0
fi
wait "$pid"

if [ -t 1 ]; then
    cat "$tmp/out"
    cat "$tmp/err" >&2 2>/dev/null
elif [ -n "$saida" ]; then
    # Com --out os resultados já foram gravados na pasta
    [ -s "$tmp/falhas" ] || zenity --info --no-markup --title="Extrator de Texto" \
        --text="Resultado salvo em:
$saida" --width=350
else
    titulo="Texto Extraído"; [ "$total" -gt 1 ] && titulo="Texto Extraído ($total arquivos)"

    # "Salvar como..." é o botão OK: o zenity devolve o texto (já com as suas edições)
    conteudo=$({ cat "$tmp/out"
      [ -n "$tempos" ] && { printf '\n--- Tempos ---\n'; cat "$tmp/err"; }
      printf '\n\n\n*** FINALIZADO ***\n'; } |
        zenity --text-info --editable --title="$titulo" --width=1000 --height=600 \
            --ok-label="Salvar como..." --cancel-label="Fechar") || conteudo=""

    if [ -n "$conteudo" ]; then
        # tira os avisos do final (tempos e FINALIZADO) e os espaços em branco sobrando
        conteudo=$(sed '/^\(--- Tempos ---\|\*\*\* FINALIZADO \*\*\*\)$/,$d' <<<"$conteudo")

        case "$fmt" in md) ext=md ;; json) ext=json ;; *) ext=txt ;; esac
        if [ "$total" -eq 1 ]; then
            sugestao="${arquivos[0]%.*}.$ext"
        else
            sugestao="$(dirname "${arquivos[0]}")/texto_extraido.$ext"
        fi
        destino=$(zenity --file-selection --save --confirm-overwrite --title="Salvar texto" \
            --filename="$sugestao") && {
            printf '%s\n' "$conteudo" > "$destino" || echo "não foi possível salvar em $destino" >> "$tmp/falhas"
        }
    fi
fi

# Arquivos que falharam (os outros continuam normalmente)
[ -s "$tmp/falhas" ] && erro "não foi possível processar:
$(cat "$tmp/falhas")"
exit 0
