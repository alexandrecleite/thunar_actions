#!/bin/bash
# by Alexandre C. Leite - pu2tki@gmail.com - (com ajuda do Claude)
# 27/09/2026 - revisado em 27/10/2026
# Extrai áudio (mp3), legenda (srt) ou vídeo (sem áudio/legendas) de um arquivo de vídeo.
# Uso: stream_extractor.sh arquivo1 [arquivo2 ...]

TITLE="Stream Extractor"
NL=$'\n'   # quebra de linha real (o zenity com --no-markup não interpreta \n)
# Fora de um terminal (ex.: Thunar), grava os erros em um log para facilitar o diagnóstico
[ -t 2 ] || exec 2>>"${TMPDIR:-/tmp}/stream_extractor.log"

FF_PID=""
TMP_OUT=""
ERR_LOG=""

die() {
    echo "$1" >&2
    zenity --error --no-markup --title="$TITLE" --text="$1" --width=400 2>/dev/null
    exit 1
}

cleanup() {
    [ -n "$FF_PID" ] && kill "$FF_PID" 2>/dev/null
    [ -n "$TMP_OUT" ] && rm -f "$TMP_OUT"
    [ -n "$ERR_LOG" ] && rm -f "$ERR_LOG"
}
trap cleanup EXIT

# --- Verificações iniciais ----------------------------------------------------
for cmd in ffmpeg ffprobe zenity; do
    command -v "$cmd" >/dev/null 2>&1 || die "Erro: o comando '$cmd' é necessário e não está instalado."
done

[ $# -eq 0 ] && die "Por favor, forneça o caminho do vídeo como argumento.

Exemplo:
./stream_extractor.sh /caminho/do/video.mp4"

# --- Processa um arquivo --------------------------------------------------------
process_file() {
    local video="$1"

    if [ ! -f "$video" ]; then
        zenity --error --no-markup --title="Arquivo não encontrado" \
            --text="O arquivo especificado não existe:${NL}$video"
        return 1
    fi

    local dir base
    dir=$(dirname -- "$video")
    base=$(basename -- "$video")
    base="${base%.*}"

    # Lista os fluxos em uma única chamada ao ffprobe (formato chave=valor, fácil de interpretar)
    local -A S_TYPE S_CODEC S_LANG S_CH S_TITLE
    local -a list=()
    local first=true line kv idx codec type lang title ch fields

    while IFS= read -r line; do
        idx="" codec="" type="" lang="" title="" ch=""
        IFS='|' read -ra fields <<< "$line"
        for kv in "${fields[@]}"; do
            case $kv in
                index=*)         idx=${kv#*=} ;;
                codec_name=*)    codec=${kv#*=} ;;
                codec_type=*)    type=${kv#*=} ;;
                channels=*)      ch=${kv#*=} ;;
                TAG:language=*)  lang=${kv#*=} ;;
                TAG:title=*)     title=${kv#*=} ;;
            esac
        done

        case $type in
            video)    label="Vídeo" ;;
            audio)    label="Áudio" ;;
            subtitle) label="Legenda" ;;
            *)        continue ;;
        esac

        S_TYPE[$idx]=$type
        S_CODEC[$idx]=$codec
        S_LANG[$idx]=$lang
        S_CH[$idx]=$ch
        S_TITLE[$idx]=$title

        if $first; then list+=("TRUE"); first=false; else list+=("FALSE"); fi
        list+=("$idx" "$label" "$codec" "${lang:-não informado}" "$title")
    done < <(ffprobe -v error \
        -show_entries stream=index,codec_type,codec_name,channels:stream_tags=language,title \
        -of compact=p=0 "$video" 2>/dev/null)

    if [ ${#list[@]} -eq 0 ]; then
        zenity --error --no-markup --title="$TITLE" \
            --text="Nenhum fluxo de vídeo, áudio ou legenda foi encontrado neste arquivo."
        return 1
    fi

    # Seleção do fluxo
    local sel rc
    sel=$(zenity --list --radiolist --no-markup \
        --title="$TITLE - $(basename -- "$video")" \
        --text="Escolha o fluxo que deseja extrair:" \
        --column="Seleção" --column="ID" --column="Tipo" --column="Codec" \
        --column="Idioma" --column="Título" \
        --print-column=2 --width=700 --height=400 \
        "${list[@]}")
    rc=$?
    # 1 = usuário cancelou; qualquer outro código diferente de 0 = falha do zenity
    if [ $rc -ne 0 ] && [ $rc -ne 1 ]; then
        echo "Falha ao abrir a lista de fluxos (zenity retornou $rc)." >&2
        zenity --error --no-markup --title="$TITLE" \
            --text="Falha ao abrir a lista de fluxos (zenity retornou $rc)."
        return 1
    fi
    [ -z "$sel" ] && return 0

    type=${S_TYPE[$sel]}
    codec=${S_CODEC[$sel]}
    lang=${S_LANG[$sel]}

    # Define extensão, sufixo e parâmetros do FFmpeg conforme o tipo do fluxo
    local ext suffix
    local -a args
    case $type in
        audio)
            suffix=""                      # mantém o nome idêntico ao do vídeo
            local a_ext a_mode="original"
            # Extensão do áudio original (cópia direta, sem recodificar)
            case $codec in
                mp3)    a_ext="mp3" ;;
                aac)    a_ext="m4a" ;;
                ac3)    a_ext="ac3" ;;
                eac3)   a_ext="eac3" ;;
                dts)    a_ext="dts" ;;
                flac)   a_ext="flac" ;;
                opus)   a_ext="opus" ;;
                vorbis) a_ext="ogg" ;;
                truehd) a_ext="thd" ;;
                pcm_*)  a_ext="wav" ;;
                *)      a_ext="mka" ;;
            esac

            # Se o original já é mp3, não há o que escolher
            if [ "$a_ext" != "mp3" ]; then
                a_mode=$(zenity --list --radiolist --no-markup --title="$TITLE" \
                    --text="Como deseja salvar o áudio?" \
                    --column="Seleção" --column="Modo" --column="Descrição" \
                    --hide-column=2 --print-column=2 --width=450 --height=250 \
                    TRUE  "original" "Original (.$a_ext) - sem recodificar" \
                    FALSE "mp3"      "Converter para MP3") || return 0
                [ -z "$a_mode" ] && return 0
            fi

            if [ "$a_mode" = "mp3" ]; then
                ext="mp3"
                args=(-map "0:$sel" -c:a libmp3lame -q:a 2)
                # MP3 só suporta até 2 canais: faz downmix de 5.1/7.1
                [ "${S_CH[$sel]:-2}" -gt 2 ] && args+=(-ac 2)
            else
                ext="$a_ext"
                args=(-map "0:$sel" -c copy)
            fi
            ;;
        subtitle)
            lang=$(echo "${lang// /}" | tr 'A-Z' 'a-z')
            if [ -n "$lang" ] && [ "$lang" != "und" ]; then
                suffix="_$lang"
            else
                suffix="_unknown"
            fi
            case $codec in
                # Legendas em imagem não podem virar srt: copia o fluxo original
                hdmv_pgs_subtitle)
                    ext="sup"
                    args=(-map "0:$sel" -c copy)
                    ;;
                dvd_subtitle|dvb_subtitle|xsub)
                    ext="mks"
                    args=(-map "0:$sel" -c copy)
                    ;;
                *)
                    local s_ext s_mode="original"
                    # Extensão da legenda original
                    case $codec in
                        subrip|srt|text|mov_text) s_ext="srt" ;;
                        ass)                      s_ext="ass" ;;
                        ssa)                      s_ext="ssa" ;;
                        webvtt)                   s_ext="vtt" ;;
                        *)                        s_ext="mks" ;;
                    esac

                    # Se o original já é srt, não há o que escolher
                    if [ "$s_ext" != "srt" ]; then
                        s_mode=$(zenity --list --radiolist --no-markup --title="$TITLE" \
                            --text="Como deseja salvar a legenda?" \
                            --column="Seleção" --column="Modo" --column="Descrição" \
                            --hide-column=2 --print-column=2 --width=450 --height=250 \
                            TRUE  "original" "Original (.$s_ext) - sem converter" \
                            FALSE "srt"      "Converter para SRT") || return 0
                        [ -z "$s_mode" ] && return 0
                    fi

                    if [ "$s_ext" = "srt" ] || [ "$s_mode" = "srt" ]; then
                        ext="srt"
                        args=(-map "0:$sel" -c:s srt)
                    else
                        ext="$s_ext"
                        args=(-map "0:$sel" -c copy)
                    fi
                    ;;
            esac
            ;;
        video)
            local v_mode="va" aud="" k v_mp4=false a_mp4=false
            local -a a_ids=()

            # Fluxos de áudio disponíveis no arquivo, em ordem
            for k in "${!S_TYPE[@]}"; do
                [ "${S_TYPE[$k]}" = "audio" ] && a_ids+=("$k")
            done
            if [ ${#a_ids[@]} -gt 0 ]; then
                mapfile -t a_ids < <(printf '%s\n' "${a_ids[@]}" | sort -n)

                # Padrão: vídeo + áudio
                v_mode=$(zenity --list --radiolist --no-markup --title="$TITLE" \
                    --text="O que deseja extrair?" \
                    --column="Seleção" --column="Modo" --column="Descrição" \
                    --hide-column=2 --print-column=2 --width=450 --height=250 \
                    TRUE  "va" "Vídeo + áudio" \
                    FALSE "v"  "Somente vídeo") || return 0
                [ -z "$v_mode" ] && return 0
            else
                v_mode="v"
            fi

            if [ "$v_mode" = "va" ]; then
                aud=${a_ids[0]}
                # Mais de uma faixa de áudio: pergunta qual usar
                if [ ${#a_ids[@]} -gt 1 ]; then
                    local -a a_list=()
                    local first_a=true
                    for k in "${a_ids[@]}"; do
                        if $first_a; then a_list+=("TRUE"); first_a=false; else a_list+=("FALSE"); fi
                        a_list+=("$k" "${S_CODEC[$k]}" "${S_LANG[$k]:-não informado}" "${S_TITLE[$k]}")
                    done
                    aud=$(zenity --list --radiolist --no-markup --title="$TITLE" \
                        --text="Qual faixa de áudio deseja incluir no vídeo?" \
                        --column="Seleção" --column="ID" --column="Codec" \
                        --column="Idioma" --column="Título" \
                        --print-column=2 --width=600 --height=350 \
                        "${a_list[@]}") || return 0
                    [ -z "$aud" ] && return 0
                fi
                suffix="_video_audio"      # evita sobrescrever o arquivo original
                args=(-map "0:$sel" -map "0:$aud" -c copy)   # cópia direta, sem recodificar
            else
                suffix="_video"
                args=(-map "0:$sel" -c copy)
            fi

            # MP4 só quando vídeo (e áudio, se houver) forem compatíveis; senão MKV
            case $codec in h264|hevc|mpeg4|av1|vp9) v_mp4=true ;; esac
            if [ -n "$aud" ]; then
                case ${S_CODEC[$aud]} in aac|mp3|ac3|eac3|opus|flac) a_mp4=true ;; esac
            else
                a_mp4=true
            fi
            if $v_mp4 && $a_mp4; then ext="mp4"; else ext="mkv"; fi
            ;;
    esac

    local out="$dir/${base}${suffix}.$ext"

    # Nunca grava por cima do próprio arquivo de origem
    if [ "$out" -ef "$video" ]; then
        out="$dir/${base}${suffix}_extraido.$ext"
    fi

    # Arquivo de saída já existe: pergunta se deseja substituir
    if [ -e "$out" ]; then
        zenity --question --no-markup --title="Arquivo já existe" --width=400 \
            --text="O arquivo final já existe:${NL}${NL}$(basename -- "$out")${NL}${NL}Deseja substituí-lo?" \
            || return 0
    fi

    # Grava em arquivo temporário e só move para o nome final se der certo
    TMP_OUT="$dir/.${base}${suffix}.tmp.$ext"
    ERR_LOG=$(mktemp)

    ffmpeg -nostdin -y -loglevel error -i "$video" "${args[@]}" "$TMP_OUT" 2>"$ERR_LOG" &
    FF_PID=$!

    # Barra de progresso: se o usuário cancelar, o zenity fecha o pipe e o laço termina
    while kill -0 "$FF_PID" 2>/dev/null; do
        echo "#Processando o fluxo selecionado..."
        sleep 0.3
    done | zenity --progress --no-markup --title="Processando" \
        --text="Processando o fluxo selecionado..." --pulsate --auto-close

    # Se o ffmpeg ainda está rodando, o usuário cancelou
    if kill -0 "$FF_PID" 2>/dev/null; then
        kill "$FF_PID" 2>/dev/null
        wait "$FF_PID" 2>/dev/null
        FF_PID=""
        rm -f "$TMP_OUT"; TMP_OUT=""
        return 0
    fi

    wait "$FF_PID"
    local rc=$?
    FF_PID=""

    if [ $rc -eq 0 ] && [ -s "$TMP_OUT" ]; then
        mv -f -- "$TMP_OUT" "$out"
        TMP_OUT=""
        zenity --info --no-markup --title="Sucesso!" \
            --text="O fluxo foi processado com sucesso!${NL}${NL}Salvo em:${NL}$out"
    else
        zenity --error --no-markup --title="Erro" --width=450 \
            --text="Houve uma falha ao tentar extrair/converter o fluxo.${NL}${NL}$(tail -n 5 "$ERR_LOG")"
    fi

    rm -f "$ERR_LOG" "$TMP_OUT"
    ERR_LOG=""; TMP_OUT=""
}

for f in "$@"; do
    process_file "$f"
done
