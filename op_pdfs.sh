#!/bin/bash
# Feito por Alexandre C. Leite - pu2tki@gmail.com 
# 23/09/2026 
# Script para Custom Action do Thunar para operações com arquivos PDF

# Captura o caminho completo do PDF enviado pelo gerenciador
PDF="$1"

# Validações iniciais básicas caso execute via shell
if [ -z "$PDF" ]; then
  zenity --error --text="Nenhum arquivo foi passado para o script."
  exit 1
fi

DIR=$(dirname "$PDF")
NOME=$(basename "$PDF" .pdf)

# 1. Abre a lista para escolha da operação (Opção de Desbloqueio adicionada)
OPERACAO=$(zenity --list --radiolist \
  --title="Gerenciador de PDF" \
  --text="Escolha a operação para:\n$NOME.pdf" \
  --width=450 --height=380 \
  --column="Ação" --column="Operação" \
  TRUE  "Comprimir PDF (Reduzir tamanho)" \
  FALSE "Desbloquear PDF (Remover senha)" \
  FALSE "Converter para Imagens (PNG)" \
  FALSE "Converter para Imagens (JPG)")

# Se o usuário cancelar ou fechar a janela, encerra de forma limpa
if [ $? -ne 0 ] || [ -z "$OPERACAO" ]; then
  exit 0
fi

# 2. Executa a operação baseada na escolha
case "$OPERACAO" in
  "Comprimir PDF (Reduzir tamanho)")
    gs -sDEVICE=pdfwrite -dCompatibilityLevel=1.4 -dPDFSETTINGS=/screen \
       -dNOPAUSE -dQUIET -dBATCH -sOutputFile="$DIR/${NOME}_encolhido.pdf" "$PDF"
    ;;

  "Desbloquear PDF (Remover senha)")
    # Tenta descriptografar sem senha primeiro (caso seja bloqueado apenas para edição)
    if qpdf --decrypt "$PDF" "$DIR/${NOME}_desbloqueado.pdf" 2>/dev/null; then
      zenity --info --text="PDF desbloqueado com sucesso!\nSalvo como: ${NOME}_desbloqueado.pdf" --width=350
    else
      # Se falhar, solicita a senha ao usuário
      SENHA=$(zenity --entry --title="PDF Protegido" --text="Digite a senha para abrir o PDF:" --hide-text)
      if [ $? -ne 0 ] || [ -z "$SENHA" ]; then exit 0; fi
      
      # Executa o qpdf usando a senha fornecida
      if qpdf --decrypt --password="$SENHA" "$PDF" "$DIR/${NOME}_desbloqueado.pdf" 2>/dev/null; then
        zenity --info --text="PDF desbloqueado com sucesso usando a senha fornecida!" --width=350
      else
        zenity --error --text="Falha ao desbloquear. Senha incorreta ou arquivo inválido." --width=350
      fi
    fi
    ;;

  "Converter para Imagens (PNG)"|"Converter para Imagens (JPG)")
    # Define o formato do pdftoppm dinamicamente baseado na escolha
    if [ "$OPERACAO" = "Converter para Imagens (PNG)" ]; then
      FMT="-png"
    else
      FMT="-jpeg"
    fi

    # Mantém sua lógica de intervalo de páginas inteligente
    INI=$(zenity --entry --title="Converter PDF" --text="Página INICIAL\n(Deixe vazio para converter TUDO):")
    if [ $? -ne 0 ]; then exit; fi

    if [ -z "$INI" ]; then
      pdftoppm $FMT -r 300 "$PDF" "$DIR/$NOME"
    else
      FIM=$(zenity --entry --title="Converter PDF" --text="Página FINAL:")
      if [ $? -eq 0 ] && [ -n "$FIM" ]; then
        pdftoppm $FMT -r 300 -f "$INI" -l "$FIM" "$PDF" "$DIR/$NOME"
      fi
    fi
    ;;
esac

exit 0
