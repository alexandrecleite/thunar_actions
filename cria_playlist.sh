#!/bin/bash

# Verifica se algum arquivo foi selecionado
if [ -z "$1" ]; then
    zenity --error --text="Nenhum arquivo selecionado."
    exit 1
fi

# Pede ao usuário o nome da playlist
NOME_PLAYLIST=$(zenity --entry --title="Criar Playlist" --text="Digite o nome da playlist (sem extensão):" --entry-text="Minha_Playlist")

if [ -z "$NOME_PLAYLIST" ]; then
    exit 0
fi

ARQUIVO_M3U="${NOME_PLAYLIST}.m3u"

# Escreve o cabeçalho padrão M3U
echo "#EXTM3U" > "$ARQUIVO_M3U"

# Passa por todos os arquivos selecionados
for arquivo in "$@"; do
    # Extrai apenas o nome do arquivo sem o caminho para usar como título
    NOME_FAIXA=$(basename "$arquivo")
    
    # Remove a extensão do arquivo (ex: .mp3, .flac) para o título ficar limpo no player
    TITULO="${NOME_FAIXA%.*}"
    
    # Escreve a tag EXTINF (o -1 indica duração indeterminada/ignorada pelo player para carregar rápido)
    echo "#EXTINF:-1,$TITULO" >> "$ARQUIVO_M3U"
    
    # Escreve a linha com o arquivo de áudio correspondente
    echo "$NOME_FAIXA" >> "$ARQUIVO_M3U"
done

# Notifica o usuário
zenity --info --text="Playlist '${ARQUIVO_M3U}' com metadados criada com sucesso!"
