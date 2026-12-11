# Minhas Custom Actions do Thunar

O **Thunar** (gerenciador de arquivos padrão do ambiente XFCE) permite adicionar comandos extras ao menu de contexto (botão direito do mouse).      
Essas são as chamadas **Ações Personalizadas** (*Custom Actions*), que possibilitam automatizar tarefas repetitivas usando comandos de terminal ou scripts próprios.   
Aqui estão as ações (e scripts correspondentes) que eu criei, para meu uso pessoal, mas que podem ser úteis para outras pessoas, então resolvi compartilhá-las.   
Fiquem a vontade para modificarem e utilizarem como quiserem. Só peço que citem a fonte.

---

<p align=center>
<img width="502" height="682" alt="janela_de_acoes" src="https://github.com/user-attachments/assets/863b2516-7d4b-4e2e-9dee-ba456dc11086" />
<img width="937" height="545" alt="menu_script" src="https://github.com/user-attachments/assets/1f3bdb01-47af-4d45-9c3f-3cc9dd1d17ce" />
</p>

## Sumário

* [Instalação Rápida dos Scripts](#instalação-rápida-dos-scripts)
* [Como criar uma Ação Personalizada](#como-criar-uma-ação-personalizada)
* [Lista das Minhas Ações](#lista-das-minhas-ações)
  * [1. Copiar Para..](#1-copiar-para)
  * [2. Mover Para...](#2-mover-para)
  * [3. Enviar via Pairdrop...](#3-enviar-via-pairdrop)
  * [4. Imprimir](#4-imprimir)
  * [5. Exiftool - Metadados](#5-exiftool---metadados)
  * [6. MediaInfo](#6-mediainfo)
  * [7. Informações de Imagens](#7-informações-de-imagens)
  * [8. Busca avançada de textos](#8-busca-avançada-de-textos)
  * [9. Comparar](#9-comparar)
  * [10. Head / Tail](#10-head--tail)
  * [11. Markdown para Texto](#11-markdown-para-texto)
  * [12. Converter Formato da Imagem](#12-converter-formato-da-imagem)
  * [13. Ver Tags MP3](#13-ver-tags-mp3)
  * [14. Adicionar Tags MP3](#14-adicionar-tags-mp3)
  * [15. Baixar legendas](#15-baixar-legendas)
  * [16. Adicionar legenda (Softsub)](#16-adicionar-legenda-softsub)
  * [17. Extrair Audio ou Legendas](#17-extrair-audio-ou-legendas)
  * [18. Codificação  8859-1 > UTF-8](#18-codificação--8859-1--utf-8)
  * [19. Fazer OCR](#19-fazer-ocr)
  * [20. Ler código de barras](#20-ler-código-de-barras)
  * [21. Processar PDF...](#21-processar-pdf)
  * [22. Converter texto para PDF](#22-converter-texto-para-pdf)
  * [23. Converter imagem para PDF](#23-converter-imagem-para-pdf)
  * [24. Converter vetor para PDF](#24-converter-vetor-para-pdf)
  * [25. Juntar PDFs](#25-juntar-pdfs)
  * [26. Converter e-books mobi](#26-converter-e-books-mobi)
  * [27. Rotacionar imagem 90°](#27-rotacionar-imagem-90)
  * [28. Rotacionar imagem 270°](#28-rotacionar-imagem-270)
  * [29. Criar Playlist](#29-criar-playlist)
  * [30. Uso de disco (Baobab)](#30-uso-de-disco-baobab)
  * [31. Maiores arquivos na pasta](#31-maiores-arquivos-na-pasta)
  * [32. Verificar versão do Windows na ISO](#32-verificar-versão-do-windows-na-iso)
  * [33. Ver fontes utilizadas](#33-ver-fontes-utilizadas)
  * [34. Scan no VirusTotal](#34-scan-no-virustotal)
* [Script de Instalação de Dependências](#script-de-instalação-de-dependências)

---

## Instalação Rápida dos Scripts

Para que os comandos funcionem sem precisar alterar os caminhos configurados nas ações, siga os passos abaixo:

1. **Instale as dependências:** Baixe e execute o script de dependências disponível [no final desta página](#script-de-instalação-de-dependências) com privilégios de administrador (`sudo`).   
2. **Crie a pasta de scripts no seu diretório pessoal:**
   ```bash
   mkdir -p ~/Scripts
   ```   
3. **Copie os scripts deste repositório** para dentro da pasta `~/Scripts`.   
4. **Dê permissão de execução** a todos os arquivos copiados:
   ```bash
   chmod +x ~/Scripts/*
   ```

*(Opcional)* Se desejar importar todas as ações de uma só vez sem cadastrá-las manualmente, você pode copiar o arquivo `uca.xml` deste repositório para `~/.config/Thunar/uca.xml` (faça um backup do seu arquivo atual antes) e reiniciar o Thunar com `thunar -q`.

---

## Como criar uma Ação Personalizada

1. No Thunar, vá no menu superior em **Editar** > **Configurar ações personalizadas...**.
2. Clique no ícone de **+** (Adicionar uma nova ação personalizada) no canto superior direito.
3. Na aba **Básico**, preencha o **Nome**, **Descrição**, **Comando** e escolha um **Ícone**. *(Opcionalmente, você pode definir um Submenu para organizar várias ações juntas).*

<p align=center>
<img width="402" height="565" alt="criar_acao" src="https://github.com/user-attachments/assets/e5e4e331-5d27-4cbe-8288-402fd7f246a8" />
</p>

4. Vá para a aba **Condições de Aparência**.
5. Defina o **Padrão de arquivo** (ex: `*` para todos ou `*.pdf` apenas para PDFs) e marque em quais tipos de arquivos a ação deve aparecer (Pastas, Arquivos de texto, Imagens, etc.).

<p align=center>
<img width="402" height="565" alt="condicoes_aparecer" src="https://github.com/user-attachments/assets/1c6cdae1-46bf-4eae-86dc-cad2ee1bf1cd" />
</p>

6. Clique em **OK** para salvar.

---

## Lista das Minhas Ações

Todas as ações abaixo estão agrupadas no submenu `=== Ações Personalizadas ===`.

### 1. Copiar Para..
* **Descrição:** Abre uma janela gráfica (Zenity) para escolher a pasta de destino e copia os itens selecionados para lá.
* **Comando:** `cp -r %F "$(zenity --file-selection --directory)"`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas, Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** Nenhum (comando direto no Thunar).
* **Dependências:** `zenity`, `coreutils`.

### 2. Mover Para...
* **Descrição:** Abre uma janela gráfica (Zenity) para escolher o destino e move os itens selecionados para lá.
* **Comando:** `mv %F "$(zenity --file-selection --directory)"`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas, Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `zenity`, `coreutils`.

### 3. Enviar via Pairdrop...
* **Descrição:** Facilita a transferência de arquivos entre dispositivos na mesma rede usando o Pairdrop.
* **Comando:** `$HOME/Scripts/pairdrop %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** `pairdrop`
* **Dependências:** `curl`, `jq`, `zenity`, `xdg-utils` (conforme estrutura do script).

### 4. Imprimir
* **Descrição:** Envia o arquivo selecionado diretamente para a impressora sem precisar abrir um editor ou visualizador.
* **Comando:** `$HOME/Scripts/imprimir_thunar.sh %F`
* **Padrões de arquivo:** `*.pdf;*.ps;*.jpg;*.jpeg;*.png;*.gif;*.txt;*.docx;*.doc;*.xlsx;*.xls;*.pptx;*.ppt;*.odt;*.ods;*.odp`
* **Aparece se a seleção contiver:** Imagens, Arquivos de texto e Outros arquivos.
* **Script utilizado:** `imprimir_thunar.sh`
* **Dependências:** `cups-client` (`lp`), `libreoffice`, `zenity`.

### 5. Exiftool - Metadados
* **Descrição:** Extrai e exibe todos os metadados do arquivo em uma janela de texto.
* **Comando:** `exiftool -a %f | zenity --width=1000 --height=600  --text-info --title="Informações sobre %n"`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `libimage-exiftool-perl` (`exiftool`), `zenity`.

<p align=center>
<img width="702" height="502" alt="resultados_;exiftool" src="https://github.com/user-attachments/assets/e2c590b3-0036-4ba8-ac5a-5c1dfb9fc04e" />
</p>

### 6. MediaInfo
* **Descrição:** Abre o arquivo de mídia na interface gráfica do programa MediaInfo para inspecionar codecs, bitrate e outras propriedades.
* **Comando:** `/usr/bin/mediainfo-gui %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de áudio e Vídeos.
* **Script utilizado:** Nenhum.
* **Dependências:** `mediainfo-gui`.

### 7. Informações de Imagens
* **Descrição:** Exibe informações das imagens, incluindo um campo de descrição personalizado adicionado por outro script.
* **Comando:** `$HOME/Scripts/identify_imgs.sh %N`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Imagens.
* **Script utilizado:** `identify_imgs.sh`
* **Dependências:** `imagemagick` (`identify`), `libimage-exiftool-perl` (`exiftool`), `zenity`.
<p align=center>
<img width="702" height="402" alt="info_imagens" src="https://github.com/user-attachments/assets/6428e611-ffdb-49b7-b129-c2ad866ede6b" />
</p>

### 8. Busca avançada de textos
#### Veja detalhes em: https://github.com/alexandrecleite/busca_rga.sh
* **Descrição:** Realiza busca de textos dentro de variados tipos de arquivos e diretórios (utilizando ripgrep-all).
* **Comando:** `$HOME/Scripts/busca_rga.sh %F`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas, Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** `busca_rga.sh`
* **Dependências:** `ripgrep-all` (`rga`), `ripgrep` (`rg`), `poppler-utils`, `pandoc`, `odt2txt`, `xlsx2csv`, `catdoc`, `ffmpeg`, `zenity`.

<p align=center>
<img width="702" height="502" alt="resultados_busca" src="https://github.com/user-attachments/assets/b9e739c5-27d3-475d-a567-835aa07e7336" />
</p>

### 9. Comparar
* **Descrição:** Compara visualmente 2 ou 3 arquivos ou pastas selecionadas usando o programa Meld.
* **Comando:** `meld %F`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas, Arquivos de texto e Outros arquivos *(aparece apenas quando 2 ou 3 itens estão selecionados)*.
* **Script utilizado:** Nenhum.
* **Dependências:** `meld`.

### 10. Head / Tail
* **Descrição:** Útil para arquivos de texto muito grandes; pergunta se você quer ver as primeiras 20 linhas (`head`) ou as últimas 20 (`tail`) e exibe o resultado.
* **Comando:** `bash -c 'opcao=$(zenity --list --radiolist --title="Escolha o Comando" --column="Marcar" --column="Opção" TRUE "head (Início)" FALSE "tail (Final)" --width=300 --height=200); if [ "$opcao" = "head (Início)" ]; then resultado=$(head -n 20 "$1"); else resultado=$(tail -n 20 "$1"); fi; echo "$resultado" | zenity --text-info --title="Resultado de $opcao" --width=1000 --height=600 --font="Monospace 10"' bash %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de texto e Outros arquivos.
* **Script utilizado:** Nenhum (comando inline em bash).
* **Dependências:** `zenity`, `coreutils` (`head`, `tail`).

### 11. Markdown para Texto
* **Descrição:** Converte arquivos em formato Markdown para texto puro.
* **Comando:** `$HOME/Scripts/md2txt.sh %F`
* **Padrões de arquivo:** `*.md;*.markdown`
* **Aparece se a seleção contiver:** Arquivos de texto.
* **Script utilizado:** `md2txt.sh`
* **Dependências:** `pandoc`, `zenity`.

### 12. Converter Formato da Imagem
* **Descrição:** Converte imagens selecionadas para outros formatos (jpg, png, webp, bmp, gif, jxl).
* **Comando:** `$HOME/Scripts/img_convert.sh %F`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Imagens.
* **Script utilizado:** `img_convert.sh`
* **Dependências:** `imagemagick` (`convert`), `zenity`.

<p align=center>
<img width="302" height="362" alt="converter_imagem_selecao" src="https://github.com/user-attachments/assets/1f4ed0c7-75c1-4556-ad05-3f1b8dcf80e3" />
</p>

### 13. Ver Tags MP3
* **Descrição:** Exibe as tags (metadados) de um ou mais arquivos MP3.
* **Comando:** `$HOME/Scripts/ver_tags_mp3.sh %F`
* **Padrões de arquivo:** `*.mp3;*.MP3`
* **Aparece se a seleção contiver:** Arquivos de áudio.
* **Script utilizado:** `ver_tags_mp3.sh`
* **Dependências:** `eyed3` (`eyeD3`), `python3-mutagen`, `zenity`.
<p align=center>
<img width="802" height="502" alt="ver_tags_mp3" src="https://github.com/user-attachments/assets/c71d3a8a-fd67-4a84-ba6b-254c37b14719" />
</p>

### 14. Adicionar Tags MP3
* **Descrição:** Busca informações na internet (Título, Autor, Ano, etc.) e adiciona ou atualiza as tags no arquivo MP3.
* **Comando:** `$HOME/Scripts/mp3tag.sh %F`
* **Padrões de arquivo:** `*.mp3;*.MP3`
* **Aparece se a seleção contiver:** Arquivos de áudio.
* **Script utilizado:** `mp3tag.sh`
* **Dependências:** `eyed3` (`eyeD3`), `libchromaprint-tools`, `python3-mutagen`, `curl`, `jq`, `zenity`.

<p align=center>
<img width="702" height="502" alt="add_tags_mp3" src="https://github.com/user-attachments/assets/99e0da14-5d61-4558-91f8-99eb4f69bb7d" />
</p>

### 15. Baixar legendas
* **Descrição:** Busca e baixa legendas no OpenSubtitles para o arquivo de vídeo selecionado.
* **Comando:** `$HOME/Scripts/OpenSubtitlesDownload.py %n`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Vídeos.
* **Script utilizado:** `OpenSubtitlesDownload.py` **----> Baixe em:** https://github.com/emericg/OpenSubtitlesDownload
* **Dependências:** `python3`, `zenity`.

### 16. Adicionar legenda (Softsub)
* **Descrição:** Embute um arquivo de legenda dentro do contêiner de vídeo (MKV/MP4) sem precisar recodificar o vídeo.
* **Comando:** `$HOME/Scripts/add_legenda.sh %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Vídeos.
* **Script utilizado:** `add_legenda.sh`
* **Dependências:** `ffmpeg`, `zenity`.
<p align=center>


### 17. Extrair Audio ou Legendas
* **Descrição:** Extrai apenas a faixa de áudio ou de legenda de arquivos de vídeo.
* **Comando:** `$HOME/Scripts/stream_extractor.sh %F`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Vídeos.
* **Script utilizado:** `stream_extractor.sh`
* **Dependências:** `ffmpeg`, `zenity`.

<p align=center>
<img width="702" height="402" alt="stream_extractor" src="https://github.com/user-attachments/assets/ef7011d9-d7af-4287-a477-fe2d30f1306b" />
</p>

### 18. Codificação  8859-1 > UTF-8
* **Descrição:** Corrige problemas de acentuação em legendas e textos antigos convertendo a codificação de ISO-8859-1 para UTF-8.
* **Comando:** `iconv -f ISO-8859-1 -t UTF-8 %f > %f.utf8`
* **Padrões de arquivo:** `*.txt;*.srt;*.doc;*.log`
* **Aparece se a seleção contiver:** Arquivos de texto e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `libc-bin` (`iconv`).

### 19. Fazer OCR
* **Descrição:** Realiza o reconhecimento óptico de caracteres (OCR) para extrair texto de imagens ou PDFs.
* **Comando:** `$HOME/Scripts/extrair_texto_imagem.sh %F`
* **Padrões de arquivo:** `*.jpg;*.jpeg;*.png;*.bmp;*.tif;*.tiff;*.gif;*.webp;*.pdf`
* **Aparece se a seleção contiver:** Imagens e Outros arquivos.
* **Script utilizado:** `extrair_texto_imagem.sh`
* **Dependências:** `indra-ocr` (via `pipx`), `tesseract-ocr`, `tesseract-ocr-por`, `poppler-utils`, `xclip`, `zenity`.

<p align=center>
<img width="502" height="689" alt="fazer_OCR" src="https://github.com/user-attachments/assets/2cd04ae9-df98-405d-b145-ea62917e11a5" />
</p>

### 20. Ler código de barras
* **Descrição:** Lê códigos de barras e QR Codes presentes em arquivos de imagem, exibe o conteúdo na tela e copia para o clipboard.
* **Comando:** `python3 $HOME/Scripts/barcode_extract.py %f | zenity --text-info --title="Código Lido" --width=600 --height=400`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Imagens.
* **Script utilizado:** `barcode_extract.py`
* **Dependências:** `python3-pil`, `python3-pyzbar`, `zbar-tools`, `zenity`.

<p align=center>
<img width="250" height="72" alt="QRCodeBarcode" src="https://github.com/user-attachments/assets/38991999-6df4-456f-8026-8d0e20f84d60" />
</p>
<p align=center>
<img width="602" height="402" alt="ler_barcodes" src="https://github.com/user-attachments/assets/6ec5fd60-5dda-4767-86f5-ba8f76278da1" />
</p>

### 21. Processar PDF...
* **Descrição:** Abre um menu de operações para PDFs (converter para PNG/JPG, comprimir ou remover senha).
* **Comando:** `bash $HOME/Scripts/op_pdfs.sh %f`
* **Padrões de arquivo:** `*.pdf;*.PDF`
* **Aparece se a seleção contiver:** Outros arquivos.
* **Script utilizado:** `op_pdfs.sh`
* **Dependências:** `poppler-utils` (`pdftoppm`), `ghostscript` (`gs`), `qpdf`, `mupdf-tools` (`mutool`), `zenity`.

<p align=center>
<img width="452" height="382" alt="processar_pdf" src="https://github.com/user-attachments/assets/483c341f-e190-4bcd-810d-0621d0c23231" />
</p>

### 22. Converter texto para PDF
* **Descrição:** Converte documentos de texto para PDF em segundo plano usando o LibreOffice.
* **Comando:** `libreoffice --headless --convert-to pdf %f --outdir %d`
* **Padrões de arquivo:** `*.txt;*.odt;*.md;*.log`
* **Aparece se a seleção contiver:** Arquivos de texto e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `libreoffice`.

### 23. Converter imagem para PDF
* **Descrição:** Converte arquivos de imagem diretamente para PDF usando o `img2pdf`.
* **Comando:** `img2pdf %f -o %f.pdf`
* **Padrões de arquivo:** `*.jpg;.jpeg;*.tif;*.tiff;*.png;*.jp2;*.j2k` *(Nota: no XML original está `.jpeg` sem o asterisco)*
* **Aparece se a seleção contiver:** Imagens e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `img2pdf`.

### 24. Converter vetor para PDF
* **Descrição:** Converte arquivos vetoriais SVG para o formato PDF.
* **Comando:** `rsvg-convert -f pdf -o %n.pdf %f`
* **Padrões de arquivo:** `*.svg`
* **Aparece se a seleção contiver:** Imagens e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `librsvg2-bin` (`rsvg-convert`).

### 25. Juntar PDFs
* **Descrição:** Mescla dois ou mais arquivos PDF selecionados em um único arquivo (`_mesclado.pdf`).
* **Comando:** `convert %F %n_mesclado.pdf`
* **Padrões de arquivo:** `*.pdf;*.PDF`
* **Aparece se a seleção contiver:** Outros arquivos *(aparece apenas quando 2 a 99 arquivos estão selecionados)*.
* **Script utilizado:** Nenhum.
* **Dependências:** `imagemagick` (`convert`), `ghostscript`.

### 26. Converter e-books mobi
* **Descrição:** Converte arquivos de e-book (MOBI, AZW3, AZW, PRC) para EPUB ou PDF.
* **Comando:** `$HOME/Scripts/mobi_convert.sh %F`
* **Padrões de arquivo:** `*.mobi;*.azw3;*.azw;*.prc`
* **Aparece se a seleção contiver:** Arquivos de texto e Outros arquivos.
* **Script utilizado:** `mobi_convert.sh`
* **Dependências:** `libmobi-tools` (`mobitool`), `pandoc`, `libreoffice`, `zenity`.

### 27. Rotacionar imagem 90°
* **Descrição:** Gira a imagem selecionada em 90 graus no sentido horário (sobrescrevendo o arquivo).
* **Comando:** `mogrify -rotate 90 %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Imagens.
* **Script utilizado:** Nenhum.
* **Dependências:** `imagemagick` (`mogrify`).

### 28. Rotacionar imagem 270°
* **Descrição:** Gira a imagem selecionada em 270 graus (90 graus no sentido anti-horário).
* **Comando:** `mogrify -rotate 270 %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Imagens.
* **Script utilizado:** Nenhum.
* **Dependências:** `imagemagick` (`mogrify`).

### 29. Criar Playlist
* **Descrição:** Gera um arquivo de playlist (`.m3u8`) a partir dos arquivos de áudio ou vídeo selecionados.
* **Comando:** `$HOME/Scripts/cria_playlist.sh %N`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de áudio e Vídeos *(aparece apenas quando 2 ou mais arquivos estão selecionados)*.
* **Script utilizado:** `cria_playlist.sh`
* **Dependências:** `zenity`, `coreutils`.

<p align=center>
<img width="306" height="251" alt="criar_playlist" src="https://github.com/user-attachments/assets/25eb95ad-5ab9-4227-88a7-6650aab1ffa9" />
</p>

### 30. Uso de disco (Baobab)
* **Descrição:** Abre o analisador de uso de disco Baobab na pasta selecionada.
* **Comando:** `baobab %d`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas.
* **Script utilizado:** Nenhum.
* **Dependências:** `baobab`.

### 31. Maiores arquivos na pasta
* **Descrição:** Lista os 20 maiores arquivos presentes dentro da pasta selecionada.
* **Comando:** `$HOME/Scripts/maiores_arqs.sh %f`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Pastas.
* **Script utilizado:** `maiores_arqs.sh`
* **Dependências:** `coreutils` (`du`, `sort`, `head`), `zenity`.

<p align=center>
<img width="752" height="502" alt="maiores_arqs" src="https://github.com/user-attachments/assets/c15b6833-218f-44c9-9abc-6cec5eaeff3e" />
</p>

### 32. Verificar versão do Windows na ISO
* **Descrição:** Lê os arquivos de imagem de instalação do Windows (`install.wim`, `install.esd`, `install.swm`) e exibe quais edições/versões estão contidas neles.
* **Comando:** `bash -c 'wimlib-imagex info %f | zenity --text-info --title="Informações da ISO" --width=800 --height=500'`
* **Padrões de arquivo:** `install.wim;install.esd;install.swm`
* **Aparece se a seleção contiver:** Arquivos de texto e Outros arquivos.
* **Script utilizado:** Nenhum.
* **Dependências:** `wimtools` (`wimlib-imagex`), `zenity`.

<p align=center>
<img width="802" height="660" alt="verificar_iso" src="https://github.com/user-attachments/assets/58a22d8e-075f-4b46-94f9-8cc34c43ae46" />
</p>

### 33. Ver fontes utilizadas
* **Descrição:** Extrai e mostra as fontes utilizadas dentro de arquivos gráficos e documentos (CorelDraw, TraceDraw, PDF, Illustrator, Office, SVG, HTML/CSS).
* **Comando:** `$HOME/Scripts/fontes_arquivo.sh %F`
* **Padrões de arquivo:** `*.tdraw;*.cdr;*.pdf;*.ai;*.doc;*.docx;*.xls;*.xlsx;*.ppt;*.pptx;*.rtf;*.odt;*.ods;*.odp;*.odg;*.svg;*.html;*.htm;*.css`
* **Aparece se a seleção contiver:** Imagens, Arquivos de texto e Outros arquivos.
* **Script utilizado:** `fontes_arquivo.sh`
* **Dependências:** `poppler-utils` (`pdffonts`), `libcdr-tools` (`cdr2xhtml`), `fontconfig` (`fc-list`), `unzip`, `zenity`.

<p align=center>
<img width="602" height="402" alt="ver_fontes" src="https://github.com/user-attachments/assets/3e69336f-5e03-4681-9e1c-9a535731ffb0" />
</p>

### 34. Scan no VirusTotal
* **Descrição:** Envia o arquivo selecionado para análise de malware na API/site do VirusTotal.
* **Comando:** `$HOME/Scripts/vt_scan.sh %F`
* **Padrões de arquivo:** `*`
* **Aparece se a seleção contiver:** Arquivos de áudio, Imagens, Arquivos de texto, Vídeos e Outros arquivos.
* **Script utilizado:** `vt_scan.sh`
* **Dependências:** `curl`, `jq`, `coreutils` (`sha256sum`), `zenity`.

<p align=center>
<img width="618" height="260" alt="resultado_virustotal" src="https://github.com/user-attachments/assets/0c6ff64b-cce9-4cdc-828f-dc36485dd771" />
</p>

---

## Script de Instalação de Dependências

**UPDATE: se preferir, pode baixar o arquivo "instalar_dependencias_thunar.sh" direto na lista de arquivos acima.**   

Para facilitar a configuração em sistemas baseados em Debian/Ubuntu/Linux Mint, utilize o script abaixo (salve como `instalar_dependencias.sh` e execute com `sudo bash instalar_dependencias.sh`) para instalar todos os pacotes e binários necessários:

```bash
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
```
