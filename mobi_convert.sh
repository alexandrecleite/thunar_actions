#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com
# 10/11/2026
# Converte ebooks .mobi (também .azw3/.azw/.prc) para EPUB com o mobitool,
# corrigindo a codificação (acentos) do EPUB gerado. Opcional: PDF via mutool.
# Uso: mobi_convert.sh [-f epub|pdf] arquivo.mobi [outros.mobi ...]
# Thunar: mobi_convert.sh %F
# Dependências: mobitool (libmobi), zip, unzip, iconv; PDF: mutool (mupdf-tools)

gui=""
[ -n "$DISPLAY$WAYLAND_DISPLAY" ] && command -v zenity >/dev/null && gui=1

# aviso <error|info|warning> <texto>
aviso() {
    if [ -n "$gui" ]; then
        zenity "--$1" --no-markup --title="mobi_convert" --text="$2" --width=400 2>/dev/null
    else
        echo "$2" >&2
    fi
}

# Corrige acentuação dentro do EPUB (reempacota no mesmo arquivo):
#  - texto em CP1252/Latin-1 sem ser UTF-8  -> converte para UTF-8
#  - texto UTF-8 "duplo" (ex.: "Ã§" em vez de "ç") -> desfaz a dupla conversão
#  - ajusta a declaração de charset/encoding para UTF-8 (e a insere nos HTML que não têm)
corrigir_epub() {
    local epub="$1" d f
    d=$(mktemp -d)
    unzip -q "$epub" -d "$d" || { rm -rf "$d"; return 1; }

    while IFS= read -r -d '' f; do
        if ! iconv -f UTF-8 -t UTF-8 "$f" >/dev/null 2>&1; then
            iconv -c -f CP1252 -t UTF-8 "$f" > "$f.new" && mv "$f.new" "$f" && corrigidos=$((corrigidos + 1)) || rm -f "$f.new"
        elif LC_ALL=C grep -qP '\xC3\x83\xC2[\x80-\xBF]' "$f"; then
            { iconv -f UTF-8 -t ISO-8859-1 "$f" > "$f.new" || iconv -f UTF-8 -t CP1252 "$f" > "$f.new"; } 2>/dev/null \
                && mv "$f.new" "$f" && corrigidos=$((corrigidos + 1)) || rm -f "$f.new"
        fi
        sed -i -E "s/(charset=|encoding=)([\"']?)[^\"' ;>?]*/\1\2UTF-8/Ig" "$f"

        # o mobitool não declara a codificação nos HTML: sem isso, muitos leitores
        # assumem Latin-1 e os acentos quebram (o mutool assume UTF-8 e não percebe)
        case "${f,,}" in
            *.html|*.xhtml|*.htm)
                grep -qi 'charset' "$f" || {
                    sed -i '0,/<head>/I s|<head>|<head><meta http-equiv="Content-Type" content="text/html; charset=UTF-8"/>|I' "$f" \
                        && corrigidos=$((corrigidos + 1)); } ;;
        esac
    done < <(find "$d" -type f \( -name '*.xhtml' -o -name '*.html' -o -name '*.htm' \
                                  -o -name '*.ncx' -o -name '*.opf' \) -print0)

    # EPUB exige o "mimetype" primeiro e sem compressão
    rm -f "$epub"
    ( cd "$d" && zip -qX0 "$epub" mimetype && zip -qXr9D "$epub" . -x mimetype )
    local r=$?
    rm -rf "$d"
    return $r
}

formato=""
while getopts "f:" op; do
    case $op in f) formato="${OPTARG,,}" ;; *) exit 1 ;; esac
done
shift $((OPTIND - 1))

[ $# -eq 0 ] && { aviso error "Uso: mobi_convert.sh [-f epub|pdf] arquivo.mobi [...]"; exit 1; }

# Formato de saída: -f, ou pergunta (zenity), ou epub por padrão na linha de comando
if [ -z "$formato" ]; then
    if [ -n "$gui" ]; then
        formato=$(zenity --list --title="Converter MOBI" --text="Converter $# arquivo(s) para:" \
            --column="Formato" EPUB PDF --width=300 --height=260 2>/dev/null)
        [ -z "$formato" ] && exit 0
        formato="${formato,,}"
    else
        formato="epub"
    fi
fi
[[ "$formato" =~ ^(epub|pdf)$ ]] || { aviso error "Formato inválido: use epub ou pdf"; exit 1; }

deps=(mobitool zip unzip iconv)
[ "$formato" = pdf ] && deps+=(mutool)
for dep in "${deps[@]}"; do
    command -v "$dep" >/dev/null || { aviso error "Programa não encontrado: $dep"; exit 1; }
done

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"; [ -n "$gui" ] && kill "$PROG_PID" 2>/dev/null' EXIT

# Janela de progresso pulsante (só no modo gráfico)
if [ -n "$gui" ]; then
    coproc PROG { exec zenity --progress --pulsate --no-cancel --auto-close \
        --title="mobi_convert" --text="Iniciando..." --width=450 2>/dev/null; }
fi

msg() {
    if [ -n "$gui" ]; then echo "# $1" >&"${PROG[1]}" 2>/dev/null; else echo "$1"; fi
}

ok=0; corrigidos=0; falhas=(); i=0

for arq in "$@"; do
    i=$((i + 1))
    nome=$(basename "$arq")

    case "${arq,,}" in
        *.mobi|*.azw3|*.azw|*.prc) ;;
        *) falhas+=("$nome (não é mobi)"); continue ;;
    esac

    # não sobrescreve: gera nome_1.epub, nome_2.epub...
    base="${arq%.*}"
    saida="$base.$formato"
    n=1
    while [ -e "$saida" ]; do
        saida="${base}_$n.$formato"
        n=$((n + 1))
    done

    msg "[$i/$#] $nome"
    out="$tmp/$i"; mkdir -p "$out"
    mobitool -e -o "$out" "$arq" >/dev/null 2>&1
    epub=("$out"/*.epub)
    if [ ! -f "${epub[0]}" ] || ! corrigir_epub "${epub[0]}"; then
        falhas+=("$nome (falha na conversão)"); continue
    fi

    if [ "$formato" = pdf ]; then
        mutool convert -o "$saida" "${epub[0]}" >/dev/null 2>&1 || { falhas+=("$nome (falha ao gerar PDF)"); continue; }
    else
        mv "${epub[0]}" "$saida"
    fi
    ok=$((ok + 1))
done

[ -n "$gui" ] && { kill "$PROG_PID" 2>/dev/null; wait "$PROG_PID" 2>/dev/null; }

if [ ${#falhas[@]} -gt 0 ]; then
    aviso warning "Convertidos: $ok
Falharam/ignorados:
$(printf '%s\n' "${falhas[@]}")"
    exit 1
fi

aviso info "Concluído: $ok arquivo(s) convertido(s) para ${formato^^}.
Arquivos internos com codificação corrigida: $corrigidos"
