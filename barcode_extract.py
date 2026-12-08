#!/usr/bin/env python3
# by Alexandre Cerqueira Leite - pu2tki@gmail.com
# 25/09/2026
# Script para ler código de barras de imagens

import sys
import os
import subprocess

# Silencia os WARNINGS da biblioteca C do zbar redirecionando o stderr
sys.stderr = open(os.devnull, 'w')

from PIL import Image
from pyzbar.pyzbar import decode

def enviar_para_clipboard(texto):
    """Injeta apenas o texto bruto do conteúdo no xclip (Clipboard)"""
    try:
        processo = subprocess.Popen(['xclip', '-selection', 'clipboard'], stdin=subprocess.PIPE, text=True)
        processo.communicate(input=texto)
    except FileNotFoundError:
        pass # Ignora silenciosamente se o xclip não estiver instalado

def extrair_texto_codigo(imagem_entrada):
    if not os.path.exists(imagem_entrada):
        print(f"Erro: O ficheiro '{imagem_entrada}' não foi encontrado.")
        sys.exit(1)

    try:
        img = Image.open(imagem_entrada)
        codigos_detectados = decode(img)
        
        if not codigos_detectados:
            print("Erro: Nenhum código de barras ou QR Code pôde ser detectado nesta imagem.")
            sys.exit(1)
            
        texto_para_zenity = ""
        lista_conteudos_brutos = []
        
        for i, codigo in enumerate(codigos_detectados, 1):
            conteudo = codigo.data.decode('utf-8')
            
            # Guarda o conteúdo bruto isolado para enviar ao clipboard
            lista_conteudos_brutos.append(conteudo)
            
            # Monta o texto formatado que o pipe vai mandar para o Zenity
            texto_para_zenity += f"--- Código {i} ---\n"
            texto_para_zenity += f"Tipo: {codigo.type}\n"
            texto_para_zenity += f"Conteúdo: {conteudo}\n\n"
            
        # Junta os conteúdos brutos separados por quebra de linha (caso haja mais de um código)
        conteudo_final_clipboard = "\n".join(lista_conteudos_brutos)
        
        # Copia SOMENTE o texto bruto do conteúdo lido
        enviar_para_clipboard(conteudo_final_clipboard)
        
        # Imprime o texto formatado que será capturado pelo '| zenity --text-info'
        print(texto_para_zenity.strip())
            
    except Exception as e:
        print(f"Erro ao processar a imagem: {e}")
        sys.exit(1)

if __name__ == "__main__":
    if len(sys.argv) < 2:
        print("Uso correto: barcode_extract.py <imagem_original>")
        sys.exit(1)
        
    extrair_texto_codigo(sys.argv[1])
