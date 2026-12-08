#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com
# 04/12/2026
# Lista as fontes usadas em arquivos:
#   .pdf .ai | .tdraw .cdr | .docx .xlsx .pptx .odt .ods .odp .odg .epub
#   .doc .xls .ppt .rtf | .svg .html .htm .css
# Uso: fontes_arquivo.sh arquivo1 [arquivo2 ...]    Thunar: fontes_arquivo.sh %F
# Dependências: zenity (só no modo gráfico), poppler-utils (pdffonts, .pdf/.ai),
#   unzip (docx, odt, epub...), libcdr-tools (cdr2xhtml, só .cdr),
#   libreoffice (só .doc .xls .ppt .rtf)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# Expressões (grep -P) que extraem o nome da fonte
# tdraw: "font_family":"X" e \"font\":\"X\" (medidas)
RE_TDRAW='[" ;](?:font_family|font-family|font)[\\":= \x27]{1,6}\K[^"\x27\\;<>{},:=]+'
# demais: OOXML (w:ascii, a:latin, <name val), ODF (svg:font-family)
# e SVG/HTML/CSS/CDR (font-family="X" ou font-family:X)
RE_XML='(?:w:ascii|w:hAnsi|a:latin typeface|<name val|svg:font-family|fo:font-family|font-family)(?:=["\x27]|:\s*["\x27]?)(?:&apos;|&quot;)?\K[^\s"\x27&;<>{},:=+/\\-][^"\x27&;<>{},:=]*'

# Mostra o texto: terminal/sem interface gráfica = stdout, senão = zenity
mostrar() {
    if [ -t 1 ] || [ -z "$DISPLAY$WAYLAND_DISPLAY" ]; then
        printf '%s' "$1"
    else
        printf '%s' "$1" | zenity --text-info --title="Fontes utilizadas" \
            --width=600 --height=400
    fi
}

# Tipo do arquivo pela extensão (vazio = não suportado)
tipo() {
    case "${1,,}" in
        *.pdf|*.ai)                                          echo pdf ;;
        *.tdraw)                                             echo tdraw ;;
        *.cdr)                                               echo cdr ;;
        *.docx|*.xlsx|*.pptx|*.odt|*.ods|*.odp|*.odg|*.epub) echo zip ;;
        *.doc|*.xls|*.ppt|*.rtf)                             echo office ;;
        *.svg|*.html|*.htm|*.css)                            echo texto ;;
    esac
}

# Escreve o conteúdo legível (texto/XML) do arquivo na saída padrão
conteudo() {
    case "$(tipo "$1")" in
        tdraw)  if gzip -t "$1" 2>/dev/null; then zcat -- "$1"; else cat -- "$1"; fi ;;
        cdr)    cdr2xhtml "$1" 2>/dev/null ;;
        zip)    unzip -p "$1" '*.xml' '*.css' '*.xhtml' 2>/dev/null ;;
        texto)  cat -- "$1" ;;
        office) # formato antigo: converte para o equivalente moderno e lê o XML
            local fmt=docx
            case "${1,,}" in *.xls) fmt=xlsx ;; *.ppt) fmt=pptx ;; esac
            rm -rf "$tmp/out"
            libreoffice -env:UserInstallation="file://$tmp/profile" --headless \
                --convert-to "$fmt" --outdir "$tmp/out" "$1" >/dev/null 2>&1
            unzip -p "$tmp"/out/* '*.xml' 2>/dev/null ;;
    esac
}

# Nomes de fonte, sem repetição (uma por linha; PDF vem como "nome<TAB>estado")
fontes() {
    case "$(tipo "$1")" in
        pdf)   # penúltimas colunas do pdffonts: emb sub uni objeto geração
               pdffonts "$1" 2>/dev/null | awk 'NR > 2 && $1 != "[none]" {
                   print $1 "\t" ($(NF-4) == "yes" ? "incorporada" : "NÃO incorporada") }' ;;
        tdraw) conteudo "$1" | grep -aoP "$RE_TDRAW" ;;
        *)     conteudo "$1" | grep -aoP "$RE_XML" ;;
    esac | sed -E 's/^[A-Z]{6}\+//; s/ +(\t|$)/\1/;
        /^(serif|sans-serif|monospace|cursive|fantasy|inherit|initial|system-ui)(\t|$)/Id' \
        | sort -u
}

if [ $# -eq 0 ]; then
    mostrar "Uso: ${0##*/} arquivo [...]  (pdf, tdraw, cdr, docx, odt, xlsx, pptx, svg, html...)"$'\n'
    exit 1
fi

saida=""
for f in "$@"; do
    saida+="=== $(basename "$f") ==="$'\n'
    if [ ! -f "$f" ]; then
        saida+="arquivo não encontrado"$'\n\n'
        continue
    fi
    t=$(tipo "$f")
    case "$t" in
        "")     saida+="tipo de arquivo não suportado"$'\n\n'; continue ;;
        pdf)    dep=pdffonts ;;
        cdr)    dep=cdr2xhtml ;;
        zip)    dep=unzip ;;
        office) dep=libreoffice ;;
        *)      dep="" ;;
    esac
    if [ -n "$dep" ] && ! command -v "$dep" >/dev/null; then
        saida+="programa não encontrado: $dep"$'\n\n'
        continue
    fi
    lista=$(fontes "$f")
    if [ -z "$lista" ]; then
        saida+="nenhuma fonte encontrada"$'\n\n'
        continue
    fi
    while IFS=$'\t' read -r fonte estado; do
        if [ -z "$estado" ]; then  # PDF já traz o estado; os demais checam no sistema
            if fc-list -q "$fonte"; then estado="instalada"; else estado="NÃO instalada"; fi
        fi
        saida+="$fonte  [$estado]"$'\n'
    done <<< "$lista"
    saida+=$'\n'
done

mostrar "$saida"
