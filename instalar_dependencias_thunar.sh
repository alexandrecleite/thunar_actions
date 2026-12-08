#!/usr/bin/env bash
# Script de automação para instalar os pacotes das Ações Personalizadas do Thunar
# Autor: Claude (a pedido de Alexandre C. Leite)
# Data: Setembro de 2026 - (Atualizado em Dez 2026)

# Cores para o terminal
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # Sem Cor

echo -e "${YELLOW}=== Verificando privilégios de superusuário... ===${NC}"
if [ "$EUID" -ne 0 ]; then
    echo -e "${RED}Erro: Por favor, execute este script como root ou usando sudo.${NC}"
    exit 1
fi

echo -e "${YELLOW}=== Atualizando as listas de pacotes (apt update)... ===${NC}"
apt update -y

# Lista de pacotes a instalar
# Obs.: o "unrar" (rarlab) fica no componente non-free do Debian; habilite-o no sources.list se a instalação falhar.
PACOTES=(
	curl
	jq
    policykit-1
    zenity
    cups-client
    libimage-exiftool-perl
    meld
    libc-bin
    tesseract-ocr
    tesseract-ocr-por
    zbar-tools
    libreoffice
    img2pdf
    librsvg2-bin
    ghostscript
    imagemagick
    ffmpeg
    baobab
    python3-pil
    python3-pyzbar
    poppler-utils
    pandoc
    odt2txt
    qpdf
    xclip
    xlsx2csv
    catdoc
    mpv
    mediainfo-gui
    ripgrep-all
    ripgrep
    unrar
	unzip
	zip
	wimtools
	python3-mutagen
	libchromaprint-tools
	eyed3
	pipx
	fonts-crosextra-carlito
	fonts-crosextra-caladea
	fonts-liberation2
	wmctrl
    libcdr-tools
	fontconfig
	coreutils
	xdg-utils
	libmobi-tools
	mupdf-tools
)

echo -e "\n${YELLOW}=== Iniciando a instalação dos pacotes necessários... ===${NC}"
for pacote in "${PACOTES[@]}"; do
    if dpkg -s "$pacote" >/dev/null 2>&1; then
        echo -e "${GREEN}[Já Instalado]${NC} $pacote"
    else
        echo -e "${YELLOW}[Instalando]${NC} $pacote..."
        apt install -y "$pacote"
        if [ $? -eq 0 ]; then
            echo -e "${GREEN}[Sucesso]${NC} $pacote instalado."
        else
            echo -e "${RED}[Falha]${NC} Não foi possível instalar $pacote."
        fi
    fi
done

# Mint/Ubuntu não têm o pacote "ripgrep-all" no apt (só o Debian). Nesse caso instala o binário
# oficial em /usr/local/bin, que está no PATH de qualquer programa (inclusive Nemo e Thunar
# abertos fora do terminal, que não enxergam ~/.local/bin nem ~/.cargo/bin).
if ! command -v rga >/dev/null 2>&1 && [ "$(uname -m)" = "x86_64" ]; then
    echo -e "\n${YELLOW}=== rga não está no apt: baixando do GitHub... ===${NC}"
    tag=$(curl -sI https://github.com/phiresky/ripgrep-all/releases/latest | sed -n 's#^location: .*/tag/##Ip' | tr -d '\r')
    if [ -n "$tag" ] && curl -fsL "https://github.com/phiresky/ripgrep-all/releases/download/$tag/ripgrep_all-$tag-x86_64-unknown-linux-musl.tar.gz" \
        | tar xz -C /usr/local/bin --strip-components=1 --no-same-owner --wildcards '*/rga' '*/rga-preproc'; then
        echo -e "${GREEN}[Sucesso]${NC} rga $tag instalado em /usr/local/bin."
    else
        echo -e "${RED}[Falha]${NC} Não foi possível instalar o rga."
    fi
fi

# indra-ocr (OCR em CPU, usado pelo extrair_texto_imagem.sh) não existe no apt: instala via pipx
# em /usr/local/bin, também visível para qualquer programa. Os modelos (~18 MB) são baixados
# na primeira execução de cada usuário.
if ! command -v indra-ocr >/dev/null 2>&1; then
    echo -e "\n${YELLOW}=== Instalando indra-ocr (pipx)... ===${NC}"
    if PIPX_HOME=/opt/pipx PIPX_BIN_DIR=/usr/local/bin pipx install indra-ocr; then
        echo -e "${GREEN}[Sucesso]${NC} indra-ocr instalado em /usr/local/bin."
    else
        echo -e "${RED}[Falha]${NC} Não foi possível instalar o indra-ocr."
    fi
fi

echo -e "\n${YELLOW}=== Verificação de ferramentas chaves ===${NC}"
FERRAMENTAS=(zenity exiftool meld tesseract zbarimg libreoffice img2pdf rsvg-convert gs convert mogrify ffmpeg baobab rga rg unrar odt2txt xlsx2csv xls2csv pdftotext pandoc iconv mobitool zip unzip mutool eyeD3 indra-ocr pdffonts cdr2xhtml fc-list)
for cmd in "${FERRAMENTAS[@]}"; do
    if command -v "$cmd" >/dev/null 2>&1; then
        echo -e "${GREEN}[OK]${NC} O comando '$cmd' está pronto para uso."
    else
        echo -e "${RED}[Alerta]${NC} O comando '$cmd' não foi mapeado corretamente no PATH."
    fi
done

echo -e "\n${GREEN}=== Concluído! Suas Custom Actions do Thunar devem funcionar perfeitamente agora. ===${NC}"
