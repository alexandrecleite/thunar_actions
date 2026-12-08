#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com 
# 20/10/2026 
# Script para imprimir arquivos de texto, imagens e planilhas a partir do Thunar.
# Dependencia: wmctrl


tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
erros=()
i=0

confirmar() {  # $1 = arquivo a visualizar, $2 = nome exibido
  [ "$PREVIA" = 1 ] || return 0
  local arq
  arq=$(basename "$1")
  xdg-open "$1" >/dev/null 2>&1 &
  sleep 1
  zenity --question --no-markup --title="Pré-visualização" \
    --text="Imprimir \"$2\"?" --ok-label="Imprimir" --cancel-label="Pular"
  local r=$?
  command -v wmctrl >/dev/null && wmctrl -c "$arq"
  return $r
}

if [ $# -ge 2 ]; then # Mude aqui o valor minimo de arqs para mostrar menu de opção
  resp=$(zenity --question --no-markup --title="Imprimir $# arquivos" \
    --text="Deseja pré-visualizar cada arquivo antes de imprimir?" \
    --ok-label="Com prévia" --cancel-label="Cancelar" \
    --extra-button="Imprimir direto")
  r=$?
  if [ $r -eq 0 ]; then
    PREVIA=1
  elif [ "$resp" = "Imprimir direto" ]; then
    PREVIA=0
  else
    exit 0
  fi
else
  PREVIA=1
fi

for f in "$@"; do
  i=$((i+1))
  nome=$(basename "$f")
  mime=$(file -b --mime-type -- "$f")
  opts=()

  case "$mime" in
    application/pdf|text/*)
      alvo="$f" ;;
    image/*)
      alvo="$f"; opts=(-o fit-to-page) ;;
    application/msword|application/vnd.ms-excel|application/vnd.ms-powerpoint|\
    application/rtf|application/vnd.openxmlformats-officedocument.*|\
    application/vnd.oasis.opendocument.*)
      out="$tmp/$i"; mkdir -p "$out"
      if libreoffice -env:UserInstallation="file://$tmp/profile" \
           --headless --convert-to pdf --outdir "$out" "$f" >/dev/null 2>&1; then
        pdf=("$out"/*.pdf)
        if [ -f "${pdf[0]}" ]; then
          alvo="${pdf[0]}"
        else
          erros+=("$nome (falha na conversão)"); continue
        fi
      else
        erros+=("$nome (falha na conversão)"); continue
      fi ;;
    *)
      erros+=("$nome (tipo não suportado: $mime)"); continue ;;
  esac

  confirmar "$alvo" "$nome" || continue
  lp "${opts[@]}" -- "$alvo" >/dev/null 2>&1 || erros+=("$nome (erro no lp)")
done

if [ ${#erros[@]} -gt 0 ]; then
  zenity --error --no-markup --title="Impressão" \
    --text="Não foi possível imprimir:
$(printf '%s\n' "${erros[@]}")"
fi
