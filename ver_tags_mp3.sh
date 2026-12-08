#!/usr/bin/env bash
# by Alexandre C. Leite - pu2tki@gmail.com

# Filtro do grep para ocultar frames indesejados do eyeD3
FILTRO="^(UserTextFrame|Frame|CommentFrame|PRIV|APIC|TXXX|COMM|^0$|dash|iso6mp41|^512$|isomiso2avc1mp41|^isom$)"

# Função principal que processa os arquivos
processar_arquivos() {
    for f in "$@"; do
        # Verifica se o arquivo realmente existe antes de processar
        if [ -f "$f" ]; then
            echo -e "=== Arquivo: $(basename "$f") ==="
            eyeD3 --no-color "$f" | grep -vE "$FILTRO"
            echo -e "\n\n"
        fi
    done
    
    echo -e "*** FINALIZADO ***"
}

# Executa a função e envia toda a saída de uma vez para o Zenity
processar_arquivos "$@" | zenity --title="Tags MP3" --text-info --width=800 --height=500 --auto-scroll
