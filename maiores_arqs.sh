#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com 
# 26/10/2026 
# Script que mostra os maiores arquivos da pasta

# Pega o caminho completo da pasta (%f do thunar ou $1 no shell)
ALVO="$1"

# Se o Thunar não enviou o segundo argumento, o próprio script calcula o nome da pasta
if [ -z "$2" ]; then
    NOME_PASTA=$(basename "$ALVO")
else
    NOME_PASTA="$2"
fi

if [ -d "$ALVO" ]; then
    cd "$ALVO" || exit
    
    # Monta o cabeçalho e a lista com o alinhamento correto
    (
      echo -e "TAMANHO\tNOME"
      echo -e "-------\t----"
      du -sh * .[^.]* 2>/dev/null | sort -hr | while read -r size path; do
          basename_item=$(basename "$path")
          echo -e "$size\t$basename_item"
      done
    ) | column -s $'\t' -t | zenity --text-info \
                                    --width=750 \
                                    --height=500 \
                                    --font="Monospace 10" \
                                    --title="Maiores Arquivos em: $NOME_PASTA"
else
    zenity --error --text="Diretório inválido ou não selecionado."
fi